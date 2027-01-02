# Class 7, Topic 7: The hidden leak, salaries through the side door

[← Topic 6: A manager decides only for their own team](06-only-my-own-team.md) · [All topics](README.md) · Next: [Topic 8: Checks in code with req.user](08-checks-in-code.md) →

**New terms**
- **Data leak:** information gets out to people who shouldn't have it, often by a way nobody thought of.
- **Navigation:** moving from one entity to a related one, for example from an employee to their salary.
- **`excluding`:** a word in a projection that leaves out some fields or associations.

---

## 7.1 The story

Asha is happy. The gate is closed, every door has a lock, and everybody sees only their own rows. She proudly tells Ravi: "Now try to find out Vikram's salary!"

Ravi tries `Salaries` and gets `403`. He smiles, and opens the **employee list**, which he is allowed to read. Then he adds a few words to the link.

## 7.2 The attack

Add these requests to `test.http` and send 58 to 63 as Ravi, **before** we repair anything:

```http
######## Topic 7: the hidden leak ########

### 58. Ravi asks for the salaries directly
GET {{svc}}/Salaries
Authorization: Basic ravi:welcome

### 59. Ravi takes the way through the employees
GET {{svc}}/Employees?$select=name&$expand=salary($select=monthlySalary)
Authorization: Basic ravi:welcome

### 60. Who earns more than 1 lakh?
GET {{svc}}/Employees?$select=name&$filter=salary/monthlySalary gt 100000
Authorization: Basic ravi:welcome

### 61. Everybody, sorted by salary
GET {{svc}}/Employees?$select=name&$orderby=salary/monthlySalary desc
Authorization: Basic ravi:welcome

### 62. Sneha's leave requests, through the employees
GET {{svc}}/Employees('E004')?$select=name&$expand=leaves($select=reason)
Authorization: Basic ravi:welcome

### 63. From my own leave request to my manager's salary
GET {{svc}}/LeaveRequests?$select=reason&$expand=employee($select=name;$expand=manager($select=name;$expand=salary))
Authorization: Basic ravi:welcome

### 64. Asha reads salaries with names
GET {{svc}}/Salaries?$expand=employee($select=name)
Authorization: Basic asha:welcome
```

| Request | Ravi gets |
| --- | --- |
| 58. `Salaries` | `403`, good |
| 59. `Employees?$expand=salary` | **every salary** |
| 60. `Employees?$filter=salary/monthlySalary gt 100000` | **Vikram and Latha** |
| 61. `Employees?$orderby=salary/monthlySalary desc` | **everybody, the best paid first** |
| 62. `Employees('E004')?$expand=leaves` | **Sneha's "Medical check-up"** |
| 63. My leave, its employee, his manager, his salary | **Vikram's 150,000** |

Look at 60 and 61 again. The answer contains **no salary at all**, only names. And still Ravi learns who earns more than 1 lakh, and who earns more than whom. By changing the number in the filter a few times, he can find every exact salary.

## 7.3 Why does this happen?

```
                 ┌──────────── employee room (Ravi may enter) ───────────┐
  Ravi ──ok──►   │  Employees ───── open door "salary" ─────► Salaries   │
                 └───────────────────────────────────────────────────────┘

  Ravi ──403──►  locked front door ─────────────────────────► Salaries
```

CAP checks the rules of the entity **at the start of the link**. That is `Employees`, and Ravi may read it. CAP Node.js does **not** check the rules of the entities that come along through `$expand`, a filter or a sort.

This isn't a bug in our code. CAP's documentation describes it as a known limit, and tells us what to do: **we** decide which doors exist in our service.

> `Employees('E002')/salary` does give `403`, because that link **ends** at the salary, and then CAP checks Salaries. Don't let this one good result fool you.

## 7.4 The fix: remove the door

In `srv/hr-service.cds`, change the line for `Employees`:

```cds
  // no way from here to salaries or leave requests
  entity Employees     as projection on db.Employees excluding { salary, leaves };
```

- The database model stays as it is. Only **this service** no longer shows the two associations.
- `manager` stays. Seeing your colleague's manager is fine, and from there the door is closed too.

## 7.5 Prove it

Send the same requests again:

| Request | Result now |
| --- | --- |
| 58 | `403`, as before |
| 59, 62, 63 | `400` Navigation property "…" does not exist in "HRService.Employees" |
| 60, 61 | `400` Property "salary" does not exist in "HRService.Employees" |
| 64. Asha: `Salaries?$expand=employee` | `200`, all salaries with names |

Asha has lost nothing. She starts from `Salaries`, where CAP checks her role HR, and walks to the employee from there.

**The direction matters:**

| Way | Is it safe? |
| --- | --- |
| From secret to public (`Salaries` → `employee`) | yes, the lock is at the start |
| From public to secret (`Employees` → `salary`) | **no**, the secret comes along unchecked |

## 7.6 A habit for every project

For each entity in a service, ask three questions:
1. Who may read this entity?
2. **Where can I walk from here?** Look at all its associations.
3. Is everything I can reach okay for *everybody* who may read this entity? If not, use `excluding`.

> In bigger apps there are often two services: one for all employees, with few fields, and one for HR, with everything. CAP recommends this. Each service then shows only what its users need.

## 7.7 Files at the end of this topic

Only one file changed.

**`srv/hr-service.cds`**
```cds
using { hr as db } from '../db/schema';

// only people who have logged in may enter
@requires: 'authenticated-user'
service HRService {
  // no way from here to salaries or leave requests
  entity Employees     as projection on db.Employees excluding { salary, leaves };
  entity Salaries      as projection on db.Salaries;
  entity LeaveRequests as projection on db.LeaveRequests actions {
    // New -> Approved
    action approveLeave() returns LeaveRequests;
    // New -> Rejected
    action rejectLeave()  returns LeaveRequests;
  };

  // who does the server think I am?
  function whoAmI() returns UserInfo;

  // what whoAmI() sends back
  type UserInfo {
    id    : String;
    roles : many String;
  }
}

// the status changes only through the two actions
annotate HRService.LeaveRequests with {
  status @readonly;
};

// who may do what (only what is granted is allowed)
annotate HRService.Employees with @restrict: [
  { grant: 'READ', to: 'Employee' },
  { grant: '*',    to: 'HR' }
];

annotate HRService.Salaries with @restrict: [
  { grant: '*', to: 'HR' }
];

annotate HRService.LeaveRequests with @restrict: [
  // ask for leave
  { grant: 'CREATE', to: 'Employee' },
  // see only my own requests
  { grant: 'READ',   to: 'Employee', where: (employee.userId = $user) },
  // withdraw my own request, while it is still New
  { grant: 'DELETE', to: 'Employee', where: (employee.userId = $user and status = 'N') },
  // see and decide the requests of my own team
  { grant: ['READ', 'approveLeave', 'rejectLeave'], to: 'Manager', where: (employee.manager.userId = $user) },
  { grant: '*', to: 'HR' }
];
```

---

**What to remember**
1. CAP checks the entity you ask for, not the ones that come along.
2. `$expand`, `$filter` and `$orderby` can all leak data.
3. `excluding` removes the way. What isn't in the service can't leak.
4. Go from secret to public, never from public to secret.

**Common mistakes**
- **Testing only the front door.** `Salaries` gives `403`, so "we are done". Always test the side doors too.
- **Testing only `$expand`.** A filter shows no secret field, and still tells the secret.
- **Testing only as HR.** Asha may see everything, so for her there's never a leak. Test with the user who has the **fewest** rights.
- **Adding an association later.** One new line in `db/schema.cds` can open a new door in the service. Ask question 2 again after each model change.

---

[← Topic 6: A manager decides only for their own team](06-only-my-own-team.md) · [All topics](README.md) · Next: [Topic 8: Checks in code with req.user](08-checks-in-code.md) →
