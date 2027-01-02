# Class 7, Topics 1 and 2: Login vs permission, users and roles

[← Topic 0: The starter project, an HR app](00-starter-project.md) · [All topics](README.md) · Next: [Topic 3: @requires, nobody gets in without a login](03-requires-login.md) →

**New terms**
- **Anonymous user:** somebody who uses the app without telling it who they are.
- **Authentication:** checking **who you are**, for example with a name and a password.
- **Authorization:** checking **what you may do**, once we know who you are.
- **Role:** a permission name that we give to a user, for example `HR`.
- **Mock user:** a pretend user for testing on our laptop. No real login system is needed.
- **Basic authentication:** the simplest kind of login: the name and password travel with every request.

---

## 2.1 The problem: the app asks nobody

Start the app with `cds watch`. **We don't log in anywhere.**

1. **See all salaries.** Open the Fiori preview for `Salaries`, or send request 2. All 7 salaries are there, for anybody.
2. **Approve a leave request.** Open the preview for `LeaveRequests`, tick Ravi's "Sister's wedding" and press **Approve**. The status changes from N to A. (Or send request 4.)
3. **Who approved it?** Open this address in the browser:

```
http://localhost:4004/odata/v4/hr/LeaveRequests(d1000000-0000-4000-8000-000000000001)
```

```json
{ "reason": "Sister's wedding", "status": "A", "modifiedBy": "anonymous" }
```

(The answer is shortened here.) CAP fills `modifiedBy` with the name of the user. Nobody logged in, so it writes `anonymous`. Was it Vikram? Was it Ravi himself? Nobody can say.

> **The app works, but it works for everybody. So its first question must be: who are you?**

## 2.2 The office building

Think of a big office.

| In the building | In our app | Name |
| --- | --- | --- |
| The guard at the gate checks your ID card | Who are you? | **Authentication** |
| Your card opens some doors and not others | What may you do? | **Authorization** |
| The card says "HR staff" | A name for a set of permissions | **Role** |

Always in this order. First the gate, then the doors. If the guard doesn't know you, nobody looks at your doors.

> Memory help: authentic**a**tion = **a**re you really Ravi? Authori**z**ation = the **z**ones you may enter.

## 2.3 Two different "no" answers

| Code | Name | The guard says | What the user can do |
| --- | --- | --- | --- |
| `401` | Unauthorized | "I don't know you." | Log in, or use the right password |
| `403` | Forbidden | "I know you, Ravi. This door isn't for you." | Ask for a role. Logging in again doesn't help |

> The name of 401, "Unauthorized", is confusing: it's really about **authentication**. Remember the guard's sentence, not the name.

We see a `401` in this topic. The first `403` comes in Topic 4.

## 2.4 A function to ask "who am I?"

At the moment we can't see who the server thinks we are. Let's add a small function. (A function only reads, so it's a GET.)

In `srv/hr-service.cds`, add this **inside** the service, after `LeaveRequests`:

```cds
  // who does the server think I am?
  function whoAmI() returns UserInfo;

  // what whoAmI() sends back
  type UserInfo {
    id    : String;
    roles : many String;
  }
```

In `srv/hr-service.js`, add this before `return super.init()`:

```js
    // FUNCTION: tell the caller who they are for the server
    this.on('whoAmI', (req) => ({
      id: req.user.id,                                     // the login name
      roles: ['Employee', 'Manager', 'HR'].filter((role) => req.user.is(role))
    }))
```

- **`req.user`** is the person who sent this request. CAP fills it for us in every handler.
- **`req.user.id`** is the login name.
- **`req.user.is('HR')`** answers true or false: does this user have the role `HR`?
- `.filter(...)` keeps only the roles for which the answer is true.

Call it without a login (request 13 in 2.7):

```json
{ "id": "anonymous", "roles": [] }
```

## 2.5 Our 7 people as mock users

In `package.json`, put a comma after `"private": true` and add the `cds` block:

```json
  "private": true,
  "cds": {
    "requires": {
      "auth": {
        "kind": "mocked",
        "users": {
          "asha":   { "password": "welcome", "roles": ["Employee", "HR"] },
          "vikram": { "password": "welcome", "roles": ["Employee", "Manager"] },
          "latha":  { "password": "welcome", "roles": ["Employee", "Manager"] },
          "ravi":   { "password": "welcome", "roles": ["Employee"] },
          "sneha":  { "password": "welcome", "roles": ["Employee"] },
          "imran":  { "password": "welcome", "roles": ["Employee"] },
          "joseph": { "password": "welcome", "roles": ["Employee"] }
        }
      }
    }
  }
```

Stop `cds watch` with Ctrl+C and start it again.

- **`auth`** is CAP's setting for "how do people log in?".
- **`"kind": "mocked"`** means mock users. It's also what CAP uses by default on your laptop, as we saw in the terminal in Topic 0.
- **`roles`** is a list, because one person can have several. Vikram is a manager **and** an employee: he also takes leave.
- The names are the same as `userId` in the `Employees` table. In Topic 5 we use that to connect the two.

**The role names are our own invention.** CAP doesn't know what "HR" means. A role does nothing until we write a rule that uses it.

## 2.6 The trap: who else can log in?

Send request 18, a name that we never created:

```json
{ "id": "hacker", "roles": [] }
```

It works! And `alice` (request 19) works too. Why?
- CAP adds its own ready-made test users (alice, bob, carol, ...) to our list.
- In `mocked`, any **other** name is accepted as well, with any password.

That's handy for a quick test, but it's confusing for us. Change **one word** in `package.json`:

```json
        "kind": "basic",
```

`basic` works the same way, but **only our own users** exist. Restart and compare:

| Request | `mocked` | `basic` |
| --- | --- | --- |
| 14. ravi, right password | `200` ravi | `200` ravi |
| 17. ravi, wrong password | `401` | `401` |
| 18. hacker | `200` hacker, no roles | `401` |
| 19. alice | `200` alice, no roles | `401` |

**We keep `basic` for the rest of the class.**

## 2.7 The requests

Add these to `test.http`. (The numbers jump from 7 to 13, so that they match the later guides.)

```http
######## Topic 2: who are you? ########

### 13. Who am I? No login
GET {{svc}}/whoAmI()

### 14. Who am I? Ravi
GET {{svc}}/whoAmI()
Authorization: Basic ravi:welcome

### 15. Who am I? Vikram
GET {{svc}}/whoAmI()
Authorization: Basic vikram:welcome

### 16. Who am I? Asha
GET {{svc}}/whoAmI()
Authorization: Basic asha:welcome

### 17. Ravi with a wrong password
GET {{svc}}/whoAmI()
Authorization: Basic ravi:hello

### 18. A name we never created
GET {{svc}}/whoAmI()
Authorization: Basic hacker:123

### 19. CAP's own test user
GET {{svc}}/whoAmI()
Authorization: Basic alice:

### 20. Ravi approves his own leave, now with a login
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000001)/HRService.approveLeave
Authorization: Basic ravi:welcome
Content-Type: application/json

{}

### 21. Ravi reads all salaries, with a login
GET {{svc}}/Salaries
Authorization: Basic ravi:welcome
```

The `Authorization` line carries the login. REST Client turns `name:password` into the right format for us.

> The header is called `Authorization`, but it carries your **authentication**. Another confusing old name.

## 2.8 Prove it

With `"kind": "basic"`:

| Request | Expected result |
| --- | --- |
| 13. No login | `200`, `anonymous`, no roles |
| 14. Ravi | `200`, `ravi`, `["Employee"]` |
| 15. Vikram | `200`, `vikram`, `["Employee", "Manager"]` |
| 16. Asha | `200`, `asha`, `["Employee", "HR"]` |
| 17. Wrong password | `401` Unauthorized |
| 18. hacker, 19. alice | `401` Unauthorized |
| 20. Ravi approves his own leave | `200`, and now `"modifiedBy": "ravi"` |
| 21. Ravi reads all salaries | `200`, **still all 7** |

Two things to notice:
1. **Request 20:** in the tour it said `anonymous`. Now we know who did it. That's already better, but he could still do it.
2. **Request 21 and request 13:** Ravi still sees the salaries, and even someone without a login gets an answer. We taught the guard to **recognise** people. We haven't told him to **stop** anybody.

That's the next topic: `@requires`.

## 2.9 Files at the end of this topic

**`package.json`**
```json
{
  "name": "hr-app",
  "version": "1.0.0",
  "type": "module",
  "dependencies": {
    "@sap/cds": "^10"
  },
  "devDependencies": {
    "@cap-js/sqlite": "^3"
  },
  "scripts": {
    "start": "cds-serve"
  },
  "private": true,
  "cds": {
    "requires": {
      "auth": {
        "kind": "basic",
        "users": {
          "asha":   { "password": "welcome", "roles": ["Employee", "HR"] },
          "vikram": { "password": "welcome", "roles": ["Employee", "Manager"] },
          "latha":  { "password": "welcome", "roles": ["Employee", "Manager"] },
          "ravi":   { "password": "welcome", "roles": ["Employee"] },
          "sneha":  { "password": "welcome", "roles": ["Employee"] },
          "imran":  { "password": "welcome", "roles": ["Employee"] },
          "joseph": { "password": "welcome", "roles": ["Employee"] }
        }
      }
    }
  }
}
```

**`srv/hr-service.cds`**
```cds
using { hr as db } from '../db/schema';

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
```

**`srv/hr-service.js`**
```js
import cds from '@sap/cds'

export default class HRService extends cds.ApplicationService {
  init() {
    const { LeaveRequests } = this.entities

    // HELPER: decide one leave request ('A' = approve, 'R' = reject)
    const decide = async (req, newStatus) => {
      const { ID } = req.params[0]                         // the request in the URL
      const leave = await SELECT.one.from(LeaveRequests, ID)
      if (!leave) return req.reject(404, 'Leave request not found')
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
1. Authentication = who are you? Authorization = what may you do?
2. `401` = I don't know you. `403` = I know you, but no.
3. In a handler, `req.user.id` is the login name, and `req.user.is('HR')` asks for a role.
4. Users and roles alone protect nothing. Rules do.

**Common mistakes**
- **Missing comma** after `"private": true` in `package.json`: the app doesn't start.
- **Role names are case-sensitive:** `hr` and `HR` are two different roles.
- **Confusing the role with the job title.** `jobTitle` is in the database, the role is in the login. Changing one doesn't change the other.
- **Using real passwords here.** `package.json` goes to Git, and everyone can read it. Mock users are for testing on your laptop only. In a real system, users and passwords live in a login service, not in our project (Topic 11).

---

[← Topic 0: The starter project, an HR app](00-starter-project.md) · [All topics](README.md) · Next: [Topic 3: @requires, nobody gets in without a login](03-requires-login.md) →
