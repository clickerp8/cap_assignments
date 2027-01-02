# Class 7, Topic 6: A manager decides only for their own team

[← Topic 5: where, I see only my own leave requests](05-only-my-own-rows.md) · [All topics](README.md) · Next: [Topic 7: The hidden leak, salaries through the side door](07-the-hidden-leak.md) →

**New terms**
- **Path:** a way through the data from one entity to the next, such as `employee.manager.userId`.
- **Data-driven rule:** a rule that gets its answer from the data, not from names written in the code.

---

## 6.1 The story

On Monday morning Vikram opens the app to approve his team's leave. The list shows one request: his own. In Topic 5 we protected everybody's privacy, and we took too much away from the managers.

And there is still the other problem. If Vikram knows the ID, he can approve **Imran's** leave, although Imran works for Latha.

Asha says it in one sentence: **"A manager sees and decides the requests of their own team, and nobody else's."**

## 6.2 One step further

In Topic 5 we went from the request to its employee. Now we go one step further, to the employee's manager:

```
  LeaveRequest ──employee──► Ravi ──manager──► Vikram       $user
                             (E003)            userId = 'vikram'  =  'vikram' ?  yes
  LeaveRequest ──employee──► Imran ─manager──► Latha
                             (E006)            userId = 'latha'   =  'vikram' ?  no
```

As a path: `employee.manager.userId`.

## 6.3 Write the rule

In `srv/hr-service.cds`, in the block for `LeaveRequests`, **replace** the line with `to: 'Manager'`:

```cds
  // see and decide the requests of my own team
  { grant: ['READ', 'approveLeave', 'rejectLeave'], to: 'Manager', where: (employee.manager.userId = $user) },
```

Two things changed:
- `'READ'` is new: managers can see their team's requests.
- The `where` is new: reading, approving and rejecting work **only for the team**.

> A `where` works for an action too, if the action is **bound** to one record. CAP looks at that record first and checks whether the rule fits. If not, our handler isn't even called.

## 6.4 The requests

Add these to `test.http`:

```http
######## Topic 6: only my own team ########

### 48. Vikram reads the leave requests
GET {{svc}}/LeaveRequests?$expand=employee($select=name)
Authorization: Basic vikram:welcome

### 49. Latha reads the leave requests
GET {{svc}}/LeaveRequests?$expand=employee($select=name)
Authorization: Basic latha:welcome

### 50. Vikram approves Ravi (his team)
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000001)/HRService.approveLeave
Authorization: Basic vikram:welcome
Content-Type: application/json

{}

### 51. Vikram approves Ravi's December leave (already approved)
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000007)/HRService.approveLeave
Authorization: Basic vikram:welcome
Content-Type: application/json

{}

### 52. Vikram approves Imran (IT, not his team)
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000003)/HRService.approveLeave
Authorization: Basic vikram:welcome
Content-Type: application/json

{}

### 53. Vikram approves his own leave
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000005)/HRService.approveLeave
Authorization: Basic vikram:welcome
Content-Type: application/json

{}

### 54. Asha approves Vikram's leave
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000005)/HRService.approveLeave
Authorization: Basic asha:welcome
Content-Type: application/json

{}

### 55. Sneha moves to IT: Asha gives her a new manager
PATCH {{svc}}/Employees('E004')
Authorization: Basic asha:welcome
Content-Type: application/json

{ "department": "IT", "manager_ID": "E005" }

### 56. Vikram approves Sneha (no longer his team)
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000002)/HRService.approveLeave
Authorization: Basic vikram:welcome
Content-Type: application/json

{}

### 57. Latha approves Sneha (now her team)
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000002)/HRService.approveLeave
Authorization: Basic latha:welcome
Content-Type: application/json

{}
```

## 6.5 Prove it

**Reading**

| Who | Sees | Why |
| --- | --- | --- |
| Ravi | 2 | his own |
| Vikram | 5 | his own 1 + his team's 4 |
| Latha | 3 | her own 1 + her team's 2 |
| Asha | 8 | HR sees all |

**Rules add up.** Vikram is Employee *and* Manager. He sees the rows from the first rule **or** the second one.

**Deciding**

| Request | Result |
| --- | --- |
| 50. Vikram approves Ravi | `200` |
| 51. Vikram approves Ravi's December leave | `409` "This request is already decided: status is A" |
| 52. Vikram approves Imran | **`403`** Forbidden |
| 53. Vikram approves his own leave | **`403`** Forbidden |
| 54. Asha approves Vikram's leave | `200` |

Why is 53 refused? Vikram has no manager in the data, so "my manager is Vikram" isn't true for his own request. The rule covers that case for free.

In Fiori, log in as `vikram` and open `LeaveRequests`: you see **Leave Requests (5)** (`images/topic-06-vikram-team.png`). Select "Medical check-up" and press **Reject**: the status changes to `R`.

> Now save any file, so that the sample data is fresh again. Otherwise Sneha's request is already decided, and request 57 below gives `409`.

## 6.6 Two checks, two jobs

Look at 51 and 52 again. Both are a "no", but for different reasons:

| | `@restrict` | Our handler |
| --- | --- | --- |
| Question | **May this person** do it? | Does this step **make sense now**? |
| Answer if no | `403` | `409` |
| Example | Imran isn't in Vikram's team | The request is already decided |
| Where | `hr-service.cds` | `hr-service.js` |
| Order | first | second |

Keep them apart. Then each rule has one place, and you know where to look.

## 6.7 Sneha moves to IT

Sneha changes from Sales to IT. Which code do we have to change? **None.**

| Request | Result |
| --- | --- |
| 55. Asha sets Sneha's manager to E005 (Latha) | `200` |
| 56. Vikram approves Sneha | `403`: not his team any more |
| 57. Latha approves Sneha | `200` |

Nowhere in our rules does it say "Vikram". The rule asks the data, and the data changed. In a real company people move every month, so this matters a lot.

## 6.8 Files at the end of this topic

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
  // see and decide the requests of my own team
  { grant: ['READ', 'approveLeave', 'rejectLeave'], to: 'Manager', where: (employee.manager.userId = $user) },
  { grant: '*', to: 'HR' }
];
```

---

**What to remember**
1. A `where` can follow a path through several entities.
2. Several matching rules add up: one **or** the other.
3. `where` also protects bound actions.
4. `403` = you may not. `409` = not in this state.
5. Write rules with relations ("the employee's manager"), never with names.

**Common mistakes**
- **The old Manager line is still there.** If `{ grant: ['approveLeave', 'rejectLeave'], to: 'Manager' }` stands next to the new line, Vikram can still approve Imran and himself, because one matching rule is enough. Replace the line, don't add to it.
- **`manager.userId` instead of `employee.manager.userId`:** the app doesn't start: *Element "manager" has not been found*. A leave request has no manager, only its employee does. Be happy about this error: CAP checks the paths in your rules before the app runs.
- **Brackets forgotten in `where: ( … )`:** CAP needs them to read it as an expression.
- **Checking the team in the handler too.** It works, but now the same rule lives in two places, and one day somebody changes only one of them.
- **Only `approveLeave` gets the `where`, and `READ` is forgotten.** Then the manager may approve requests that they can't see.

---

[← Topic 5: where, I see only my own leave requests](05-only-my-own-rows.md) · [All topics](README.md) · Next: [Topic 7: The hidden leak, salaries through the side door](07-the-hidden-leak.md) →
