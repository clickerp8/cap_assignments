# Class 7, Topic 5: where, I see only my own leave requests

[← Topic 4: @restrict, every door gets its own lock](04-restrict-by-role.md) · [All topics](README.md) · Next: [Topic 6: A manager decides only for their own team](06-only-my-own-team.md) →

**New terms**
- **`where`:** the part of a rule that says **which rows** it is for.
- **`$user`:** the login name of the person who sends the request.
- **Row-level security:** two people open the same list and each sees only their own rows. CAP's documentation calls it *instance-based* access control.

---

## 5.1 The story

Sneha has a medical check-up on 11 January. She wrote that into her leave request, because HR needs to know. In the canteen, Ravi asks her: "Are you ill?"

He did nothing forbidden. Our rule says "employees may read leave requests", and that means **all** of them.

Sneha is right to be angry. Ravi should see **his own** requests and no others.

## 5.2 The missing question

| Question | Part of the rule | Example |
| --- | --- | --- |
| What? | `grant` | `'READ'` |
| Who? | `to` | `'Employee'` |
| **Which rows?** | **`where`** | `employee.userId = $user` |

```cds
{ grant: 'READ', to: 'Employee', where: (employee.userId = $user) }
```

Read it aloud: "grant reading to employees, **where** the login name of the request's employee is the person asking".

- `$user` is `ravi` when Ravi asks, and `sneha` when Sneha asks.
- `employee.userId` goes from the leave request to its employee, and takes the login name there.

```
  LeaveRequest ──employee──► Employees            $user
  "Medical check-up"         userId = 'sneha'  =  'ravi' ?   no  → hidden
  "Sister's wedding"         userId = 'ravi'   =  'ravi' ?   yes → shown
```

Remember Topic 0? We said that `userId` is "only text in a table". **Now it has a job:** it connects the person who logged in with their row in `Employees`.

## 5.3 Write the rules

In `srv/hr-service.cds`, **replace** the block for `LeaveRequests`:

```cds
annotate HRService.LeaveRequests with @restrict: [
  // ask for leave
  { grant: 'CREATE', to: 'Employee' },
  // see only my own requests
  { grant: 'READ',   to: 'Employee', where: (employee.userId = $user) },
  // withdraw my own request, while it is still New
  { grant: 'DELETE', to: 'Employee', where: (employee.userId = $user and status = 'N') },
  { grant: ['approveLeave', 'rejectLeave'], to: 'Manager' },
  { grant: '*',                             to: 'HR' }
];
```

What changed:
- The old rule with `['READ', 'CREATE']` is split into two, because only reading gets a `where`.
- There is a new rule for **withdrawing**: I may delete my own request, but only while it is New. An approved leave is already in the manager's plan. In a `where`, we can combine conditions with `and` and `or`.

## 5.4 The requests

Add these to `test.http`:

```http
######## Topic 5: only my own rows ########

### 39. Ravi reads the leave requests
GET {{svc}}/LeaveRequests?$expand=employee($select=name)
Authorization: Basic ravi:welcome

### 40. Sneha reads the leave requests
GET {{svc}}/LeaveRequests?$expand=employee($select=name)
Authorization: Basic sneha:welcome

### 41. Asha reads the leave requests
GET {{svc}}/LeaveRequests?$expand=employee($select=name)
Authorization: Basic asha:welcome

### 42. Ravi tries a filter for Sneha
GET {{svc}}/LeaveRequests?$filter=employee/name eq 'Sneha Patil'
Authorization: Basic ravi:welcome

### 43. Ravi opens Sneha's request by its ID
GET {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000002)
Authorization: Basic ravi:welcome

### 44. Ravi withdraws Sneha's request
DELETE {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000002)
Authorization: Basic ravi:welcome

### 45. Ravi withdraws his approved request (24 Dec)
DELETE {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000007)
Authorization: Basic ravi:welcome

### 46. Ravi withdraws his New request (4 to 6 Jan)
DELETE {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000001)
Authorization: Basic ravi:welcome

### 47. Vikram reads the leave requests
GET {{svc}}/LeaveRequests?$expand=employee($select=name)
Authorization: Basic vikram:welcome
```

## 5.5 Prove it

**Reading: the same link, four different answers**

| Request | Who | Sees |
| --- | --- | --- |
| 39 | Ravi | 2 requests, both his |
| 40 | Sneha | 2 requests, both hers |
| 47 | Vikram | 1 request, his own |
| 41 | Asha | all 8 |

**Ravi tries to get around it**

| Request | Result |
| --- | --- |
| 42. A filter for Sneha | `200`, but an empty list `[]` |
| 43. Sneha's request by its ID | `404` Not Found |

**Withdrawing**

| Request | Result |
| --- | --- |
| 44. Sneha's request | `403` Forbidden |
| 45. His approved request | `403` Forbidden |
| 46. His New request | `204`, deleted |

In Fiori, log in as `ravi` in a private window and open `LeaveRequests`: **Leave Requests (2)** (`images/topic-05-ravi-own-leave.png`). We changed nothing on the screen.

## 5.6 How does it work?

CAP adds our `where` to **every** database query, whatever the client asks for:

```
  Ravi sends:       LeaveRequests?$filter=employee/name eq 'Sneha Patil'

  CAP asks the DB:  ... WHERE  employee.name = 'Sneha Patil'      (Ravi's filter)
                        AND    employee.userId = 'ravi'           (our rule)
```

No row can fulfil both, so the list is empty. Ravi can add filters, but he can't remove ours.

**Why `404` and not `403` in request 43?** With our filter, the row isn't there for Ravi. That's also safer: `403` would tell him "this exists, but not for you".

> For a delete, CAP does answer `403`. It notices that the row exists and that the rule doesn't fit.

## 5.7 What is still open?

- **Vikram sees only his own request.** But he has to approve his team's leave! We took too much away from managers.
- **He can still approve Imran's leave** if he knows the ID, because the rule for the two actions has no `where` yet.

Both get fixed in the next topic.

## 5.8 Files at the end of this topic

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
  // ask for leave
  { grant: 'CREATE', to: 'Employee' },
  // see only my own requests
  { grant: 'READ',   to: 'Employee', where: (employee.userId = $user) },
  // withdraw my own request, while it is still New
  { grant: 'DELETE', to: 'Employee', where: (employee.userId = $user and status = 'N') },
  { grant: ['approveLeave', 'rejectLeave'], to: 'Manager' },
  { grant: '*',                             to: 'HR' }
];
```

---

**What to remember**
1. `where` answers the question "which rows?".
2. `$user` is the login name of the person asking.
3. CAP adds the condition to every query. The client can't switch it off.
4. Hidden rows look as if they don't exist: an empty list or `404`.

**Common mistakes**
- **The old rule is still in the list.** One matching rule is enough. If `{ grant: ['READ', 'CREATE'], to: 'Employee' }` is still there, Ravi sees all 8 again.
- **Comparing the wrong field:** `employee.name = $user` compares "Ravi Kumar" with `ravi`. There's no error, but everybody sees an empty list.
- **Filtering only in Fiori.** A filter on the screen is for comfort. The `where` in the service is the protection.
- **A login without a row in `Employees`.** That person can log in, but sees no leave requests, because no `userId` matches.

---

[← Topic 4: @restrict, every door gets its own lock](04-restrict-by-role.md) · [All topics](README.md) · Next: [Topic 6: A manager decides only for their own team](06-only-my-own-team.md) →
