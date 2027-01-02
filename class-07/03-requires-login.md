# Class 7, Topic 3: @requires, nobody gets in without a login

[← Topics 1 and 2: Login vs permission, users and roles](02-login-vs-permission.md) · [All topics](README.md) · Next: [Topic 4: @restrict, every door gets its own lock](04-restrict-by-role.md) →

**New terms**
- **`@requires`:** an annotation that says which role a user needs to come in.
- **Pseudo role:** a role that CAP gives by itself. Nobody has to assign it.
- **`authenticated-user`:** the pseudo role of everybody who has logged in.

---

## 3.1 The story

The guard at our gate now recognises Ravi, Vikram and Asha. But look at request 13 again: somebody **without any card** still gets an answer. The guard says "I don't know you, please come in!"

We need to close the gate.

## 3.2 One line closes the gate

In `srv/hr-service.cds`, add two lines directly above `service HRService`:

```cds
// only people who have logged in may enter
@requires: 'authenticated-user'
service HRService {
```

Read it as: "to use HRService, you must be a logged-in user".

- It's **one line for the whole service**: all entities, both actions, `whoAmI()` and even `$metadata`.
- We didn't add `authenticated-user` to anybody in `package.json`. CAP gives this pseudo role to everyone who logs in with the right password.

```
  request ──► gate: logged in? ──no──► 401
                    │
                   yes
                    ▼
        Employees, Salaries, LeaveRequests, actions, whoAmI()
```

## 3.3 Prove it

Add these requests to `test.http`:

```http
######## Topic 3: nobody gets in without a login ########

### 22. All salaries, no login
GET {{svc}}/Salaries

### 23. $metadata, no login
GET {{svc}}/$metadata

### 24. Who am I? No login
GET {{svc}}/whoAmI()

### 25. Approve Imran's leave, no login
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000003)/HRService.approveLeave
Content-Type: application/json

{}

### 26. All salaries as Ravi
GET {{svc}}/Salaries
Authorization: Basic ravi:welcome
```

| Request | Before | Now |
| --- | --- | --- |
| 22. Salaries, no login | `200` | `401` |
| 23. `$metadata`, no login | `200` | `401` |
| 24. whoAmI, no login | `200` anonymous | `401` |
| 25. Approve, no login | `200` | `401` |
| 26. Salaries as Ravi | `200` | `200`, **still all 7** |

> **Requests 1 to 7 now give `401` too.** That's correct: they have no login. To use one of them again, add this line under its URL:
> `Authorization: Basic asha:welcome`

## 3.4 In the browser

1. Open a **private (incognito) window** and go to `http://localhost:4004`. The welcome page still opens without a login. It's CAP's own test page and not part of our service.
2. Click **Salaries**. Now the browser asks for a name and a password. Enter `ravi` and `welcome`.
3. You see the data. Open the **Fiori preview** for `Salaries`: it works too, without asking again.

Where does the popup come from? With the `401`, the server also sends a small header, `WWW-Authenticate: Basic`. It tells the browser: "ask the user for a name and password". We didn't build that window.

**To switch to another user:** the browser remembers the login until you close it. So close **all** private windows, open a new one, and log in as somebody else.

## 3.5 What we have, and what is missing

| | Now |
| --- | --- |
| Strangers come in | no, `401` |
| We know who did something | yes, `modifiedBy` has a name |
| Ravi reads all salaries | **still possible** |
| Ravi approves his own leave | **still possible** |

We closed the gate. Inside the building, all doors are still open. In the next topic, each door gets its own lock: `@restrict`.

## 3.6 Files at the end of this topic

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
```

---

**What to remember**
1. `@requires: 'authenticated-user'` above the service means: no login, no entry.
2. CAP gives `authenticated-user` by itself. It's a pseudo role.
3. A login answers "who are you?". It doesn't answer "what may you do?".

**Common mistakes**
- **A spelling mistake in the role:** `'authenticated-users'` starts without any error, but then everyone gets `403`, even Asha. CAP thinks it's a role of our own, and nobody has it.
- **The line in the wrong place:** it must be directly above `service`. Above an entity, it protects only that entity.
- **"I logged in as Asha, but I still see Ravi":** the browser remembered the old login. Close all private windows.
- **"Login is on, so we are safe."** Ravi has a login, and he still sees every salary.

---

[← Topics 1 and 2: Login vs permission, users and roles](02-login-vs-permission.md) · [All topics](README.md) · Next: [Topic 4: @restrict, every door gets its own lock](04-restrict-by-role.md) →
