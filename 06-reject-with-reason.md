# Class 6, Topic 6: An action with a parameter, reject(reason)

[← Topic 5: Our first action, approve()](05-first-action-approve.md) · [All topics](README.md) · [Next: Topic 7: Submit as an action, and lock the status →](07-submit-action-lock-status.md)

**New terms**
- **Parameter:** an input value the caller sends to an action, here the `reason`.
- **`not null` on a parameter:** the caller must send a value. CAP checks it before our code runs.
- **`@readonly`:** an annotation that says "users can't write this field". CAP quietly ignores any value they send for it.

---

## 6.1 The need

Arjun opens Rahul's claim CLM-2026-002 and the hotel bill is missing. He wants to **reject** it, and Rahul must know **why**, otherwise he can't fix it.

So `reject` is like `approve`, with one difference: it needs an **input**, the reason. And we need a place to **store** it.

## 6.2 A field for the reason: `db/schema.cds`

In the `Claims` entity, add one line below `total`:

```cds
  rejectReason : String(200);   // filled by the reject action
```

## 6.3 Declare the action: `srv/claim-service.cds`

Add `reject` below `approve`:

```cds
using { expenses as db } from '../db/schema';

service ClaimService {
  entity Claims     as projection on db.Claims actions {
    action approve() returns Claims;
    action reject(reason : String not null) returns Claims;
  };
  entity ClaimItems as projection on db.ClaimItems;
  @readonly entity Employees  as projection on db.Employees;
  @readonly entity Categories as projection on db.Categories;
}
```

- `reason : String`: the parameter, with its type, like a field.
- `not null`: the reason is **required**. In CAP, action parameters are optional unless you say `not null`.

## 6.4 The handler: `srv/claim-service.js`

Add this below the `approve` handler:

```js
    // reject: a bound action with a parameter, the reason
    this.on('reject', 'Claims', async (req) => {
      const { ID } = req.params[0]
      const { reason } = req.data
      const claim = await SELECT.one.from(Claims).where({ ID })
      if (!claim) {
        return req.reject(404, 'Claim not found')
      }
      if (claim.status !== 'S') {
        return req.reject(409, `Claim ${claim.claimNo} is not submitted, so it cannot be rejected`)
      }
      if (reason.trim().length < 10) {
        return req.reject(400, 'Please give a reason of at least 10 characters')
      }
      await UPDATE(Claims, ID).with({ status: 'R', rejectReason: reason })
      return SELECT.one.from(Claims).where({ ID })
    })
```

What's new compared with `approve`:
- `const { reason } = req.data`: the **parameters** arrive in `req.data`. The **key** of the claim is still in `req.params`.

| Where | What's in it | Example |
| --- | --- | --- |
| `req.params[0]` | which claim (from the URL) | `{ ID: 'c1000000-…-002' }` |
| `req.data` | the action's parameters (from the body) | `{ reason: 'Hotel bill is missing for 5 Dec' }` |

- `reason.trim().length < 10`: `trim()` removes spaces at the start and end, so `"          "` doesn't count as a reason. `"ok"` is not a real reason either.
- `UPDATE … .with({ status: 'R', rejectReason: reason })`: two fields in one write.

> Notice: `reject` here is our **action** name, `req.reject(…)` is CAP's way to **stop with an error**. Same word, two different things. Say it out loud in class.

## 6.5 Prove it

Save any file (fresh data). Add to `test.http`:

```http
### 22. Reject without a reason
POST {{svc}}/Claims(c1000000-0000-4000-8000-000000000002)/reject
Content-Type: application/json

{}

### 23. Reject with a useless reason
POST {{svc}}/Claims(c1000000-0000-4000-8000-000000000002)/reject
Content-Type: application/json

{ "reason": "no" }

### 24. Arjun rejects Rahul's claim CLM-2026-002 with a real reason
POST {{svc}}/Claims(c1000000-0000-4000-8000-000000000002)/reject
Content-Type: application/json

{ "reason": "Hotel bill is missing for 5 Dec" }
```

| Request | Result | Who checked it |
| --- | --- | --- |
| 22. No reason | `400` "Provide the missing value.", `ASSERT_MANDATORY`, `"target": "reason"` | CAP, because of `not null` |
| 22 with `{ "reason": "" }` | same `ASSERT_MANDATORY` | CAP: an empty text counts as missing |
| 23. `"no"` | `400` "Please give a reason of at least 10 characters" | our code |
| 24. Real reason | `200`, `"status": "R"`, `"rejectReason": "Hotel bill is missing for 5 Dec"` | |
| 24 again | `409` "… is not submitted, so it cannot be rejected" | our code |
| 18 (approve 002) now | `409` "… is not submitted …" | A rejected claim can't be approved any more |

## 6.6 Close the side door: `@readonly`

Try to write the reason directly, on a New claim:

```http
### 25. Write a reject reason with PATCH
PATCH {{svc}}/Claims(c1000000-0000-4000-8000-000000000006)
Content-Type: application/json

{ "rejectReason": "sneaky" }
```

`200`, and `"rejectReason": "sneaky"`. Anyone can fake a rejection reason. Add this at the end of **`srv/constraints.cds`**:

```cds
annotate ClaimService.Claims with {
  rejectReason @readonly;   // only the reject action may fill it
};
```

Save (fresh data), send request 25 again: `200`, but `"rejectReason": null`. CAP **quietly ignored** the value. Then send request 24: the action still fills it, because our code writes straight to the database (Topic 5, the front door).

> **Rule:** a field that only an action may fill gets `@readonly`. We'll do the same for `status` in Topic 7.

---

**Full `srv/claim-service.js` after Topic 6:**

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

    // reject: a bound action with a parameter, the reason
    this.on('reject', 'Claims', async (req) => {
      const { ID } = req.params[0]
      const { reason } = req.data
      const claim = await SELECT.one.from(Claims).where({ ID })
      if (!claim) {
        return req.reject(404, 'Claim not found')
      }
      if (claim.status !== 'S') {
        return req.reject(409, `Claim ${claim.claimNo} is not submitted, so it cannot be rejected`)
      }
      if (reason.trim().length < 10) {
        return req.reject(400, 'Please give a reason of at least 10 characters')
      }
      await UPDATE(Claims, ID).with({ status: 'R', rejectReason: reason })
      return SELECT.one.from(Claims).where({ ID })
    })

    return super.init()
  }
}
```

---

**Common mistakes**
- **Reading the reason from `req.params`:** it's `undefined`. Parameters are in `req.data`, the key is in `req.params`.
- **Forgetting `rejectReason` in `db/schema.cds`:** the `UPDATE` fails with an error about an unknown element. Add the field, save, and `cds watch` restarts.
- **No `not null`:** a call without a reason reaches our code, and `reason.trim()` crashes on `undefined` (Topic 5: a crash can stop the server).
- **Body with the wrong name** (`{ "text": "…" }`): `400` "Property "text" does not exist in reject". The name in the body must match the CDS parameter.
- **Mixing up `reject` the action and `req.reject` the error:** `this.on('reject', …)` is our action. `req.reject(400, …)` stops the request.
- **Expecting `@readonly` to give an error:** it doesn't. The value is just dropped, with `200`.

---

[← Topic 5: Our first action, approve()](05-first-action-approve.md) · [All topics](README.md) · [Next: Topic 7: Submit as an action, and lock the status →](07-submit-action-lock-status.md)
