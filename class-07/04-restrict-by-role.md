# Class 7, Topic 4: @restrict, every door gets its own lock

[← Topic 3: @requires, nobody gets in without a login](03-requires-login.md) · [All topics](README.md) · Next: [Topic 5: where, I see only my own leave requests](05-only-my-own-rows.md) →

**New terms**
- **`@restrict`:** an annotation with a list of rules: who may do what with this entity.
- **Privilege:** one rule in that list, such as "Employees may read".
- **`grant`:** what is allowed, for example `READ` or the name of an action.
- **`to`:** the role that gets it.

---

## 4.1 The story

The gate is closed, and only our 7 people come in. But inside, every door is still open: Ravi reads the salaries and approves his own leave.

Asha writes down her rules on paper:

| | Employee | Manager | HR |
| --- | --- | --- | --- |
| **Employee list** | read | read | everything |
| **Salaries** | nothing | nothing | everything |
| **Leave requests** | read, ask for leave | + approve, reject | everything |

That table is all we need. We only have to translate it.

## 4.2 One rule is one sentence

```cds
{ grant: 'READ', to: 'Employee' }
```

Read it aloud: "**grant** reading **to** employees".

What can stand behind `grant`:

| Word | Means |
| --- | --- |
| `'READ'` | read |
| `'CREATE'`, `'UPDATE'`, `'DELETE'` | one kind of change |
| `'WRITE'` | create, update and delete together |
| `'approveLeave'` | the name of our action |
| `'*'` | everything, actions too |
| `['READ', 'CREATE']` | a list: each of these |

> **A payoff from Class 6:** "approve" is an action with its own name, so it can have its own lock. If approving were just an UPDATE of the status field, we couldn't tell it apart from any other change.

## 4.3 Write the rules

Add this at the end of `srv/hr-service.cds`:

```cds
// who may do what (only what is granted is allowed)
annotate HRService.Employees with @restrict: [
  { grant: 'READ', to: 'Employee' },
  { grant: '*',    to: 'HR' }
];

annotate HRService.Salaries with @restrict: [
  { grant: '*', to: 'HR' }
];

annotate HRService.LeaveRequests with @restrict: [
  { grant: ['READ', 'CREATE'],              to: 'Employee' },
  { grant: ['approveLeave', 'rejectLeave'], to: 'Manager' },
  { grant: '*',                             to: 'HR' }
];
```

Compare it with Asha's table, line by line. It's the same thing.

**How CAP reads the rules**
1. **What isn't granted is refused.** There is no "forbid" rule. `Salaries` doesn't mention `Employee` at all, and that's enough to keep Ravi out.
2. **One matching rule is enough.** Vikram has two roles, Employee and Manager, so he gets the rights of both.
3. **The gate still counts.** Somebody without a login never reaches these rules: `401` from `@requires`.

## 4.4 The requests

Add these to `test.http`:

```http
######## Topic 4: every door gets its own lock ########

### 27. Ravi reads all salaries
GET {{svc}}/Salaries
Authorization: Basic ravi:welcome

### 28. Vikram reads all salaries
GET {{svc}}/Salaries
Authorization: Basic vikram:welcome

### 29. Asha reads all salaries
GET {{svc}}/Salaries
Authorization: Basic asha:welcome

### 30. Ravi raises his own salary
PATCH {{svc}}/Salaries('S003')
Authorization: Basic ravi:welcome
Content-Type: application/json

{ "monthlySalary": 160000 }

### 31. Ravi reads the employee list
GET {{svc}}/Employees
Authorization: Basic ravi:welcome

### 32. Ravi changes his job title
PATCH {{svc}}/Employees('E003')
Authorization: Basic ravi:welcome
Content-Type: application/json

{ "jobTitle": "Sales Director" }

### 33. Ravi asks for leave
POST {{svc}}/LeaveRequests
Authorization: Basic ravi:welcome
Content-Type: application/json

{
  "employee_ID": "E003",
  "fromDate": "2027-02-01",
  "toDate": "2027-02-02",
  "reason": "Bank work"
}

### 34. Ravi approves his own leave
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000001)/HRService.approveLeave
Authorization: Basic ravi:welcome
Content-Type: application/json

{}

### 35. Vikram approves Ravi's leave
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000001)/HRService.approveLeave
Authorization: Basic vikram:welcome
Content-Type: application/json

{}

### 36. Ravi deletes Sneha's request
DELETE {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000002)
Authorization: Basic ravi:welcome

### 37. Vikram approves Imran's leave (Imran is in IT!)
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000003)/HRService.approveLeave
Authorization: Basic vikram:welcome
Content-Type: application/json

{}

### 38. Ravi reads all leave requests
GET {{svc}}/LeaveRequests?$expand=employee($select=name)
Authorization: Basic ravi:welcome
```

## 4.5 Prove it

| Request | Who | Result |
| --- | --- | --- |
| 27. Read salaries | Ravi | **`403`** Forbidden |
| 28. Read salaries | Vikram | **`403`** Forbidden |
| 29. Read salaries | Asha | `200`, all 7 |
| 30. Raise own salary | Ravi | **`403`** |
| 31. Employee list | Ravi | `200` |
| 32. Change job title | Ravi | **`403`** |
| 33. Ask for leave | Ravi | `201`, status `N` |
| 34. Approve own leave | Ravi | **`403`** |
| 35. Approve Ravi's leave | Vikram | `200`, `"modifiedBy": "vikram"` |
| 36. Delete Sneha's request | Ravi | **`403`** |

**Request 27 is our first `403`.** The guard knows Ravi very well, but this door isn't for him.

What anybody could do at the start of the class, read all salaries and approve any leave, is stopped for Ravi. **And we wrote no JavaScript.** The rules stand in the model, where everyone can read them, even Asha.

## 4.6 And in Fiori?

Open a private window, log in as `ravi`, and open the Fiori preview.

- **Salaries:** an error, "Forbidden", and an empty table (`images/topic-04-ravi-salaries-forbidden.png`).
- **Leave Requests:** tick "Sister's wedding" and press **Approve**: "Forbidden", and the status stays `N` (`images/topic-04-ravi-approve-forbidden.png`).

The data is safe, because the service checks every request, whoever sends it. But Ravi still *sees* a button that never works for him. That isn't nice. We look at it in Topic 9.

> The button is still visible, but the data is protected. That's the right order. The other way round, a hidden button and an open service, protects nothing. **Protect first, then make it pretty.**

## 4.7 Two doors are still half open

Send request 38 as Ravi. He sees **all** leave requests, also this one:

```json
{ "reason": "Medical check-up", "employee": { "name": "Sneha Patil" } }
```

That's private. Ravi may read leave requests, but only **his own**.

Then send request 37. Vikram approves **Imran's** leave, and it works. But Imran is in IT, and his manager is Latha.

Our rules know **what** and **who**. They don't know **which rows**. That's the next topic: `where`.

## 4.8 Files at the end of this topic

Only one file changed.

**`srv/hr-service.cds`**
```cds
using { hr as db } from '../db/schema';

// only people who have logged in may enter
@requires: 'authenticated-user'
service HRService {
  entity Employees     as projection on db.Employees;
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
  { grant: ['READ', 'CREATE'],              to: 'Employee' },
  { grant: ['approveLeave', 'rejectLeave'], to: 'Manager' },
  { grant: '*',                             to: 'HR' }
];
```

---

**What to remember**
1. One rule = `grant` (what) + `to` (which role).
2. What isn't granted is refused.
3. With several rules, one match is enough.
4. Action names can be granted like `READ` or `CREATE`.

**Common mistakes**
- **Forgetting an entity.** An entity without `@restrict` is open to everyone who can log in. When you add a new entity, write its rules in the same minute.
- **A spelling mistake in a role:** `to: 'Employe'` gives no error. The employees just get `403`.
- **Giving a Manager only the two actions.** A user with *only* the role Manager could approve, but couldn't read the list. That's why Vikram has **both** roles in `package.json`.
- **`grant: '*'` "to make it work".** It also allows deleting. Grant only what the person needs for the job.

---

[← Topic 3: @requires, nobody gets in without a login](03-requires-login.md) · [All topics](README.md) · Next: [Topic 5: where, I see only my own leave requests](05-only-my-own-rows.md) →
