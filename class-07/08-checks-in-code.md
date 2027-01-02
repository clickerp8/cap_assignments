# Class 7, Topic 8: Checks in code with req.user

[← Topic 7: The hidden leak, salaries through the side door](07-the-hidden-leak.md) · [All topics](README.md) · Next: [Topic 9: The same Fiori app, three users](09-three-users-in-fiori.md) →

**New terms**
- **Impersonation:** pretending to be somebody else.
- **Four-eyes principle:** an important decision needs two different people. One asks, another one decides.

---

## 8.1 The story: two holes are left

**Hole 1: Ravi plays a joke.** He asks for leave, but he writes Sneha's employee number into the request. The app saves it. Sneha wonders why she has a day off.

**Hole 2: Asha is in a hurry.** She needs Friday off. She asks for leave, and approves it herself.

Why don't our rules stop this?

| Hole | Why `@restrict` can't help |
| --- | --- |
| 1. A request in Sneha's name | `where` checks rows that **already exist**. A new request isn't in the database yet |
| 2. Approving your own leave as HR | HR has `grant: '*'`. There is no rule that says "everything **except** …" |

For these two, we write code. We already know the tool: `req.user`.

## 8.2 Fix 1: don't ask, know it

Who is asking for leave? The app shouldn't ask the client. **It already knows**, because Ravi has logged in.

In `srv/hr-service.js`, first add `Employees` to the line at the top of `init()`:

```js
    const { Employees, LeaveRequests } = this.entities
```

Then add this handler:

```js
    // a new leave request belongs to the person who is logged in
    this.before('CREATE', 'LeaveRequests', async (req) => {
      if (req.user.is('HR') && req.data.employee_ID) return   // HR may ask for somebody else
      const me = await SELECT.one.from(Employees).where({ userId: req.user.id })
      if (!me) return req.reject(403, 'Your login does not belong to an employee')
      req.data.employee_ID = me.ID
    })
```

Line by line:
1. `before('CREATE', …)`: it runs before the new request is saved.
2. If the user is HR **and** sent an employee number, we leave it alone. Asha may enter leave for somebody who is ill at home.
3. For everybody else, we look up the employee whose `userId` is the login name.
4. No employee found? Then this login can't ask for leave: `403`.
5. We write the employee number ourselves. Whatever Ravi sent is **overwritten**.

One small change in `db/schema.cds`. The client doesn't have to send the employee any more, so we remove `@mandatory`:

```cds
entity LeaveRequests : cuid, managed {
  employee : Association to Employees;   // filled from the login
```

> **The golden rule: never trust who the client says he is.** Take the person from the login, never from the data.

## 8.3 Fix 2: nobody decides their own leave

Change the helper `decide` in `srv/hr-service.js`:

```js
    // HELPER: decide one leave request ('A' = approve, 'R' = reject)
    const decide = async (req, newStatus) => {
      const { ID } = req.params[0]                         // the request in the URL
      const leave = await SELECT.one.from(LeaveRequests, ID)
        .columns('status', 'employee.userId as owner')     // owner = login name of the employee
      if (!leave) return req.reject(404, 'Leave request not found')
      if (leave.owner === req.user.id) {
        return req.reject(403, 'You cannot decide your own leave request')
      }
      if (leave.status !== 'N') {
        return req.reject(409, `This request is already decided: status is ${leave.status}`)
      }
      await UPDATE(LeaveRequests, ID).with({ status: newStatus })
      return SELECT.one.from(LeaveRequests, ID)            // the changed request
    }
```

What's new:
- `.columns('status', 'employee.userId as owner')`: we read the status, and the login name of the employee. We call it `owner`.
- If the owner is the person who is asking, we say no: `403`.

The helper works for approve **and** reject, so one check covers both actions.

## 8.4 The requests

Add these to `test.http`:

```http
######## Topic 8: checks in code ########

### 65. Ravi asks for leave in Sneha's name
POST {{svc}}/LeaveRequests
Authorization: Basic ravi:welcome
Content-Type: application/json

{
  "employee_ID": "E004",
  "fromDate": "2027-02-10",
  "toDate": "2027-02-11",
  "reason": "Fun with Sneha's leave"
}

### 66. Ravi asks for leave, only the dates and a reason
POST {{svc}}/LeaveRequests
Authorization: Basic ravi:welcome
Content-Type: application/json

{
  "fromDate": "2027-02-15",
  "toDate": "2027-02-16",
  "reason": "Visit to parents"
}

### 67. Asha enters leave for Sneha
POST {{svc}}/LeaveRequests
Authorization: Basic asha:welcome
Content-Type: application/json

{
  "employee_ID": "E004",
  "fromDate": "2027-02-18",
  "toDate": "2027-02-18",
  "reason": "Entered by HR"
}

### 68. Asha asks for her own leave
POST {{svc}}/LeaveRequests
Authorization: Basic asha:welcome
Content-Type: application/json

{
  "ID": "d1000000-0000-4000-8000-000000000020",
  "fromDate": "2027-02-22",
  "toDate": "2027-02-23",
  "reason": "Family visit"
}

### 69. Asha approves her own leave
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000020)/HRService.approveLeave
Authorization: Basic asha:welcome
Content-Type: application/json

{}

### 70. Asha approves Vikram's leave
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000005)/HRService.approveLeave
Authorization: Basic asha:welcome
Content-Type: application/json

{}
```

> Request 68 sends its own `ID`. We do this only for the test, so that request 69 knows which one to approve.

## 8.5 Prove it

| Request | Before | Now |
| --- | --- | --- |
| 65. Ravi sends Sneha's number | saved for Sneha | `201`, `"employee_ID": "E003"`: saved for **Ravi** |
| 66. Ravi sends no number | `400` | `201`, saved for Ravi |
| 67. Asha enters leave for Sneha | `201` | `201`, `"employee_ID": "E004"` |
| 68. Asha asks for leave, no number | `400` | `201`, saved for Asha |
| 69. Asha approves her own leave | `200` | **`403`** "You cannot decide your own leave request" |
| 70. Asha approves Vikram's leave | `200` | `200` |

**Think:** nobody can approve Asha's own leave now, because she is the only person in HR. What would a real company do? (For example a second person in HR, or a manager for Asha.) The program shows us a question that the company has to answer.

## 8.6 Rules first, code second

| Use `@restrict` for | Use code for |
| --- | --- |
| who may read, create, change, delete | filling in the person from the login |
| which rows | "everything except …" |
| who may call an action | checks that need several steps |

If both are possible, take `@restrict`. It's shorter, it can't be forgotten in one handler, and everybody can read it.

## 8.7 Files at the end of this topic

**`db/schema.cds`**
```cds
namespace hr;

using { cuid, managed } from '@sap/cds/common';

// N = New, A = Approved, R = Rejected
type LeaveStatus : String(1) enum {
  New      = 'N';
  Approved = 'A';
  Rejected = 'R';
}

entity Employees {
  key ID         : String(10);
      name       : String(100);
      department : String(50);
      jobTitle   : String(50);
      userId     : String(50);                // the login name of this employee
      manager    : Association to Employees;  // empty for HR and for managers
      salary     : Association to one Salaries on salary.employee = $self;
      leaves     : Association to many LeaveRequests on leaves.employee = $self;
}

entity Salaries {
  key ID            : String(10);
      employee      : Association to Employees;
      monthlySalary : Decimal(10, 2);         // in INR
}

entity LeaveRequests : cuid, managed {
  employee : Association to Employees;   // filled from the login
  fromDate : Date @mandatory;
  toDate   : Date @mandatory;
  reason   : String(200);
  status   : LeaveStatus default 'N';
}
```

**`srv/hr-service.js`**
```js
import cds from '@sap/cds'

export default class HRService extends cds.ApplicationService {
  init() {
    const { Employees, LeaveRequests } = this.entities

    // a new leave request belongs to the person who is logged in
    this.before('CREATE', 'LeaveRequests', async (req) => {
      if (req.user.is('HR') && req.data.employee_ID) return   // HR may ask for somebody else
      const me = await SELECT.one.from(Employees).where({ userId: req.user.id })
      if (!me) return req.reject(403, 'Your login does not belong to an employee')
      req.data.employee_ID = me.ID
    })

    // HELPER: decide one leave request ('A' = approve, 'R' = reject)
    const decide = async (req, newStatus) => {
      const { ID } = req.params[0]                         // the request in the URL
      const leave = await SELECT.one.from(LeaveRequests, ID)
        .columns('status', 'employee.userId as owner')     // owner = login name of the employee
      if (!leave) return req.reject(404, 'Leave request not found')
      if (leave.owner === req.user.id) {
        return req.reject(403, 'You cannot decide your own leave request')
      }
      if (leave.status !== 'N') {
        return req.reject(409, `This request is already decided: status is ${leave.status}`)
      }
      await UPDATE(LeaveRequests, ID).with({ status: newStatus })
      return SELECT.one.from(LeaveRequests, ID)            // the changed request
    }

    this.on('approveLeave', 'LeaveRequests', (req) => decide(req, 'A'))
    this.on('rejectLeave',  'LeaveRequests', (req) => decide(req, 'R'))

    // FUNCTION: tell the caller who they are for the server
    this.on('whoAmI', (req) => ({
      id: req.user.id,                                     // the login name
      roles: ['Employee', 'Manager', 'HR'].filter((role) => req.user.is(role))
    }))

    return super.init()
  }
}
```

---

**What to remember**
1. `where` protects existing rows. For new rows, fill in the important fields yourself.
2. Take the person from `req.user.id`, never from the request data.
3. `req.user.is('HR')` asks for a role in code.
4. Rules first, code second.

**Common mistakes**
- **Only checking instead of overwriting:** "if the number is wrong, refuse". That works too, but then every client has to send a number that the server already knows.
- **Forgetting `await`** in front of `SELECT`: `me` is then a promise and not an employee, and `me.ID` is `undefined`.
- **Forgetting `if (!me)`:** a login without an employee crashes with "Cannot read properties of undefined".
- **Names in the code:** `if (req.user.id === 'asha')`. Next month HR has a new colleague. Ask for the role, not for the person.

---

[← Topic 7: The hidden leak, salaries through the side door](07-the-hidden-leak.md) · [All topics](README.md) · Next: [Topic 9: The same Fiori app, three users](09-three-users-in-fiori.md) →
