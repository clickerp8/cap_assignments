# Class 6, Topic 5: Our first action, approve()

[← Topic 4: CRUD, actions and functions](04-crud-actions-functions.md) · [All topics](README.md) · [Next: Topic 6: An action with a parameter, reject(reason) →](06-reject-with-reason.md)

**New terms**
- **`on` handler for an action:** the code that **is** the action. CAP has no built-in logic for `approve`, so `on` is where all of it lives.
- **`req.params`:** the key of the record in the URL. For `Claims(…002)/approve` it holds the claim's ID.
- **`409 Conflict`:** an HTTP status that means "the request is fine, but the record is in the wrong state for it", such as approving a claim that isn't submitted.
- **`$metadata`:** the service's description document. Every entity, field and action is listed there.

---

## 5.1 Declare the action in CDS

Open **`srv/claim-service.cds`** and give `Claims` an `actions` block:

```cds
using { expenses as db } from '../db/schema';

service ClaimService {
  entity Claims     as projection on db.Claims actions {
    action approve() returns Claims;
  };
  entity ClaimItems as projection on db.ClaimItems;
  @readonly entity Employees  as projection on db.Employees;
  @readonly entity Categories as projection on db.Categories;
}
```

- `actions { … }` after the entity makes the action **bound**: it belongs to one claim.
- `approve()`: no parameters. The claim comes from the URL.
- `returns Claims`: the action sends back the approved claim, so the caller sees the new status.

**What is "Claims" in `returns Claims`?** It's the **entity name in our service**, the same `Claims` as in the line `entity Claims as projection on db.Claims`. Its full name is `ClaimService.Claims` (you'll see that in `$metadata`).

| You write | It means |
| --- | --- |
| `returns Claims` | send back **one** claim (the name is plural, but it's one record) |
| `returns many Claims` | send back a **list** of claims |
| `returns String` | send back one value, such as a message |
| nothing (`action approve();`) | send back nothing: the caller gets `204 No Content` (we tested it) |

We return the claim because Fiori (Topic 9) uses it to refresh the screen.

Save. `cds watch` restarts. Open `http://localhost:4004/odata/v4/claim/$metadata` and search for `approve`:

```xml
<Action Name="approve" IsBound="true" EntitySetPath="in">
  <Parameter Name="in" Type="ClaimService.Claims"/>
  <ReturnType Type="ClaimService.Claims"/>
</Action>
```

`IsBound="true"`: OData knows it belongs to a claim. Now call it: add this to `test.http`:

```http
### 18. Arjun approves Rahul's submitted claim CLM-2026-002
POST {{svc}}/Claims(c1000000-0000-4000-8000-000000000002)/approve
Content-Type: application/json

{}
```

Send it: `501` "Service "ClaimService" has no handler for "approve ClaimService.Claims"". CAP knows the action exists, but not what it should do. That's our job.

## 5.2 Write the handler

In `srv/claim-service.js`, add this above `return super.init()`:

```js
    // approve: a bound action on one claim
    this.on('approve', 'Claims', async (req) => {
      const { ID } = req.params[0]
      const claim = await SELECT.one.from(Claims).where({ ID })
      if (!claim) {
        return req.reject(404, 'Claim not found')
      }
      if (claim.status !== 'S') {
        return req.reject(409, `Claim ${claim.claimNo} is not submitted, so it cannot be approved`)
      }
      await UPDATE(Claims, ID).with({ status: 'A' })
      return SELECT.one.from(Claims).where({ ID })
    })
```

Read it line by line:
- `this.on('approve', 'Claims', …)`: "**on** the event `approve` for `Claims`, run this". The action name replaces `'CREATE'` or `'UPDATE'`.
- `const { ID } = req.params[0]`: `req.params` is a list of keys from the URL. `[0]` is the first, our claim: `{ ID: 'c1000000-…-002' }`. The `{ ID }` takes the ID out of it.
- `if (!claim)`: someone could send an ID that doesn't exist. Then `claim` is `undefined`.
- `if (claim.status !== 'S')`: **the business rule**: only a Submitted claim can be approved. `409` says "wrong state".
- `await UPDATE(Claims, ID).with({ status: 'A' })`: write the new status to the database.
- `return SELECT.one…`: send the approved claim back (that's the `returns Claims` from the CDS).

## 5.3 Prove it

Save any file (fresh data). Add these requests to `test.http`:

```http
### 19. Approve claim CLM-2026-006, which is New
POST {{svc}}/Claims(c1000000-0000-4000-8000-000000000006)/approve
Content-Type: application/json

{}

### 20. Neha approves Kavya's claim CLM-2026-004 (long OData form)
POST {{svc}}/Claims(c1000000-0000-4000-8000-000000000004)/ClaimService.approve
Content-Type: application/json

{}

### 21. Approve a claim that doesn't exist
POST {{svc}}/Claims(c1000000-0000-4000-8000-000000000099)/approve
Content-Type: application/json

{}
```

| Request | Result | What it proves |
| --- | --- | --- |
| 18. Approve 002 (Submitted) | `200`, `"status": "A"` | The correct approval works now |
| 18 again | `409` "Claim CLM-2026-002 is not submitted, so it cannot be approved" | You can't approve twice |
| 19. Approve 006 (New) | `409` "… is not submitted …" | No jumping from New to Approved |
| 20. Long form | `200`, `"status": "A"` | Strict OData name works too |
| 21. Unknown ID | `404` Claim not found | Our `if (!claim)` guard |

Compare with Topic 3: request 15 (PATCH) was blocked, request 16 (PATCH a New claim) was allowed. Now it's the other way round, as the business wants.

## 5.4 Wait: why didn't the lock block us?

Our `before('UPDATE', 'Claims')` lock refuses changes to submitted claims. But `approve` changed claim 002, which **was** submitted. Why?

### The building with a front door

Think of our app as an office building:

```
   test.http / Fiori / another system
                │
                │  HTTP request (PATCH, POST …/approve, GET …)
                ▼
   ┌──────────────────────── ClaimService (the front door) ────────────────────────┐
   │                                                                               │
   │   before handlers   ──►   on handler   ──►   after handlers                    │
   │   (the guard:            (the work)          (tell the world)                 │
   │    lock, checks)                                                              │
   └───────────────────────────────────┬───────────────────────────────────────────┘
                                       │
                                       ▼
                              ┌──────────────────┐
                              │    Database      │   (the archive room)
                              └──────────────────┘
```

- The **service** (`ClaimService`) is the **front door**. Every request from outside comes through it, and our `before` handlers are the **guard** at that door.
- The **database** is the archive room behind the door. It just stores rows. It doesn't know any of our rules.

### Two different journeys

**Journey 1: Rahul sends `PATCH` (request 15)**

```
  PATCH Claims(002) {status:'A'}
        │
        ▼
  ClaimService ── before UPDATE (lock) ── "002 is submitted!" ──► 400, stop
        ✗ never reaches the database
```

The request comes from **outside**, so it must pass the guard. The lock stops it.

**Journey 2: Arjun sends `POST …/approve` (request 18)**

```
  POST Claims(002)/approve
        │
        ▼
  ClaimService ── on approve (our code, already INSIDE the building)
                        │
                        │  UPDATE(Claims, ID).with({ status: 'A' })
                        ▼
                     Database   ✓ saved
```

The request passes the front door **once**, as the event `approve`, not as `UPDATE`. So the lock (which listens to `UPDATE`) is not asked. Inside our `on approve` handler, the line `await UPDATE(Claims, ID)…` talks **straight to the database**. It doesn't go out and in again through the front door, so no `before UPDATE` handler runs.

| | `PATCH` from outside (request 15) | `UPDATE(...)` inside our code |
| --- | --- | --- |
| Event at the front door | `UPDATE` | `approve` |
| Runs our `before UPDATE` lock? | **yes** | **no** |
| Who checks the rules? | the lock | the `approve` handler itself (`status !== 'S'`) |

> **That's the deal:** code inside an action has a master key, so it must check its own rules. That's why our `approve` handler checks `claim.status !== 'S'` itself.

### Proof: send it through the front door on purpose

CAP has a way to send a query **through the service** instead of straight to the database: `this.run(...)`. Try it (then change it back):

```js
      await this.run(UPDATE(Claims, ID).with({ status: 'A' }))
```

Save (fresh data), send request 18: `400` "Claim CLM-2026-002 is submitted and cannot be changed". Now the update went out and in through the front door, so the guard stopped our own action. We tested it. Change the line back to `await UPDATE(Claims, ID).with({ status: 'A' })`.

Send request 15 again (PATCH status to `A` on a submitted claim): still `400`. The front door is still locked for outsiders.

---

**Full `srv/claim-service.js` after Topic 5:**

```js
import cds from '@sap/cds'

export default class ClaimService extends cds.ApplicationService {
  init() {
    const { Claims, ClaimItems } = this.entities

    // give each new claim the next number, read from the database
    this.before('CREATE', 'Claims', async (req) => {
      const year = new Date().getFullYear()
      const last = await SELECT.one.from(Claims)
        .columns('claimNo')
        .where({ claimNo: { like: `CLM-${year}-%` } })
        .orderBy('claimNo desc')
      const lastNumber = last ? Number(last.claimNo.slice(-3)) : 0
      req.data.claimNo = `CLM-${year}-${String(lastNumber + 1).padStart(3, '0')}`
    })

    // a submitted claim cannot be changed
    this.before('UPDATE', 'Claims', async (req) => {
      const claim = await SELECT.one.from(Claims).where({ ID: req.data.ID })
      if (claim.status === 'S') {
        return req.reject(400, `Claim ${claim.claimNo} is submitted and cannot be changed`)
      }
    })

    // no duplicate expenses inside one claim
    this.before('CREATE', 'Claims', (req) => {
      const seen = []
      for (const item of req.data.items ?? []) {
        const key = `${item.expenseDate} ${item.category_code}`
        if (seen.includes(key)) {
          req.error(400, `Duplicate: ${item.category_code} on ${item.expenseDate} is claimed twice`)
        }
        seen.push(key)
      }
    })

    // no expense claimed again in another claim
    this.before('CREATE', 'Claims', async (req) => {
      for (const item of req.data.items ?? []) {
        const found = await SELECT.one.from(ClaimItems)
          .columns('claim.claimNo as claimNo')
          .where({
            expenseDate: item.expenseDate,
            category_code: item.category_code,
            'claim.employee_ID': req.data.employee_ID
          })
        if (found) {
          req.error(400, `${item.category_code} on ${item.expenseDate} is already claimed in ${found.claimNo}`)
        }
      }
    })

    // fill the submit date when a claim is submitted
    this.before('UPDATE', 'Claims', (req) => {
      if (req.data.status === 'S') {
        req.data.submittedAt = new Date().toISOString()
      }
    })

    // the total of a new claim is the sum of its items
    this.before('CREATE', 'Claims', (req) => {
      let total = 0
      for (const item of req.data.items ?? []) {
        total += Number(item.amount)
      }
      req.data.total = total
    })

    // tell the manager after a claim is submitted
    this.after('UPDATE', 'Claims', async (result, req) => {
      if (req.data.status !== 'S') return
      const claim = await SELECT.one.from(Claims)
        .columns('claimNo', 'total', 'employee.name as employee', 'employee.manager.name as manager', 'employee.manager.email as email')
        .where({ ID: req.data.ID })
      if (!claim.manager) {
        console.log(`No manager for ${claim.employee}, so no email`)
        return
      }
      console.log(`
  ------------------------------------------------
  EMAIL to:  ${claim.manager} <${claim.email}>
  Subject:   New expense claim ${claim.claimNo}
  ${claim.employee} submitted claim ${claim.claimNo}
  for ${claim.total} INR. Please review it.
  ------------------------------------------------`)
    })

    // approve: a bound action on one claim
    this.on('approve', 'Claims', async (req) => {
      const { ID } = req.params[0]
      const claim = await SELECT.one.from(Claims).where({ ID })
      if (!claim) {
        return req.reject(404, 'Claim not found')
      }
      if (claim.status !== 'S') {
        return req.reject(409, `Claim ${claim.claimNo} is not submitted, so it cannot be approved`)
      }
      await UPDATE(Claims, ID).with({ status: 'A' })
      return SELECT.one.from(Claims).where({ ID })
    })

    return super.init()
  }
}
```

---

**Common mistakes**
- **Forgetting `if (!claim)`:** with a wrong ID, `claim.status` throws "Cannot read properties of undefined", and in our test **the whole `cds watch` server shut down**. Every student's app stops. Always check before you use a result.
- **`this.before('approve', …)` instead of `this.on`:** the check runs, but then `501` "no handler". An action needs an `on`.
- **`this.on('approve', …)` without `'Claims'`:** it still works (tested), because it then listens to `approve` on *any* entity. Write `'Claims'` anyway: if another entity gets an `approve` later, the handler would run for it too.
- **The name in JS differs from CDS** (`'Approve'` vs `approve`): `501`. Names are case-sensitive.
- **`req.data.ID` instead of `req.params[0]`:** `req.data` holds the action's *parameters* (none here), so it's `{}` and you get `404` Claim not found for every claim. The key of a bound action is in `req.params`.
- **Missing `await` before `UPDATE`:** the response may come back before the save, and the status looks unchanged.
- **GET instead of POST:** `405 Method Not Allowed`.

---

[← Topic 4: CRUD, actions and functions](04-crud-actions-functions.md) · [All topics](README.md) · [Next: Topic 6: An action with a parameter, reject(reason) →](06-reject-with-reason.md)
