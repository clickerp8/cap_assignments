# Class 6, Topic 7: Submit as an action, and lock the status

[← Topic 6: An action with a parameter, reject(reason)](06-reject-with-reason.md) · [All topics](README.md) · [Next: Topic 8: A function, remainingLimit() →](08-function-remaining-limit.md)

**New terms**
- **Refactor:** change how code is built without changing what the user gets. Here: the same "submit" behaviour, now as an action.
- **`after` on an action:** a handler that runs after the action worked, like `after UPDATE`, but for our own step.

---

## 7.1 The last side door

Approve and reject are now actions. But **submit** is still a PATCH of the status. Save any file (fresh data) and send **request 16** from Topic 3 again:

```http
### 16. Approve claim CLM-2026-006, which was NEVER submitted
PATCH {{svc}}/Claims(c1000000-0000-4000-8000-000000000006)
Content-Type: application/json

{ "status": "A" }
```

`200`, `"status": "A"`. A New claim is still approved with one PATCH. As long as users can write `status`, every rule we built today can be skipped.

**The fix, in two moves:**
1. Make **submit** an action too.
2. Mark `status` as `@readonly`. Then **only** our actions can change it.

## 7.2 Declare it: `srv/claim-service.cds`

Add `submit` above `approve`:

```cds
using { expenses as db } from '../db/schema';

service ClaimService {
  entity Claims     as projection on db.Claims actions {
    action submit()  returns Claims;
    action approve() returns Claims;
    action reject(reason : String not null) returns Claims;
  };
  entity ClaimItems as projection on db.ClaimItems;
  @readonly entity Employees  as projection on db.Employees;
  @readonly entity Categories as projection on db.Categories;
}
```

## 7.3 The handler: `srv/claim-service.js`

Add this **above** the `approve` handler:

```js
    // submit: a bound action, the employee sends the claim to the manager
    this.on('submit', 'Claims', async (req) => {
      const { ID } = req.params[0]
      const claim = await SELECT.one.from(Claims).where({ ID })
      if (!claim) {
        return req.reject(404, 'Claim not found')
      }
      if (claim.status !== 'N' && claim.status !== 'R') {
        return req.reject(409, `Claim ${claim.claimNo} is already submitted or approved`)
      }
      const items = await SELECT.from(ClaimItems).where({ claim_ID: ID })
      if (items.length === 0) {
        return req.reject(400, 'Add at least one item before you submit')
      }
      await UPDATE(Claims, ID).with({
        status: 'S',
        submittedAt: new Date().toISOString(),
        rejectReason: null
      })
      return SELECT.one.from(Claims).where({ ID })
    })
```

What's new:
- `claim.status !== 'N' && claim.status !== 'R'`: `&&` means "and". A claim can be submitted when it's **New**, or **Rejected** (Rahul fixed it and sends it again).
- The items check: we read the items with `SELECT` and count them with `.length`.
- `submittedAt` is filled here now, and `rejectReason: null` clears the old reason on a resubmit.

> **Why check the items in code?** We already have `@assert` "Add at least one item before you submit" in `constraints.cds`. But we tested it: without the code check, an empty claim **can** be submitted through the action. Annotations check what comes in through the **front door**. Our `UPDATE` inside the action goes straight to the database, like in Topic 5. So inside an action, the action checks.

## 7.4 Move the old code

Two older handlers were written for "submit by PATCH". They now need a change:

**1. Delete** the "fill the submit date" handler (`before UPDATE` with `submittedAt`). The action fills it now. The status can't be PATCHed any more, so this handler would never run.

**2. Change** the "tell the manager" handler: it listened to `after UPDATE`. Now it must listen to **`after submit`**. Replace the whole handler with:

```js
    // tell the manager after a claim is submitted
    this.after('submit', 'Claims', async (result, req) => {
      const claim = await SELECT.one.from(Claims)
        .columns('claimNo', 'total', 'employee.name as employee', 'employee.manager.name as manager', 'employee.manager.email as email')
        .where({ ID: req.params[0].ID })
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
```

Only two things changed: `'UPDATE'` became `'submit'`, and the ID comes from `req.params[0].ID`. The line `if (req.data.status !== 'S') return` is gone: `after submit` only runs when a submit worked.

> The rule "check in `before`, act in `after`" works for actions too: `before submit`, `on submit`, `after submit`.

## 7.5 Lock the status: `srv/constraints.cds`

Add `status` to the `@readonly` block from Topic 6:

```cds
annotate ClaimService.Claims with {
  rejectReason @readonly;   // only the reject action may fill it
  status       @readonly;   // only the actions may change it
};
```

## 7.6 Prove it

Save (fresh data). Add to `test.http`:

```http
### 26. Rahul submits CLM-2026-006
POST {{svc}}/Claims(c1000000-0000-4000-8000-000000000006)/submit
Content-Type: application/json

{}

### 27. A new claim with no items, sent as "already submitted"
POST {{svc}}/Claims
Content-Type: application/json

{ "title": "Empty claim", "employee_ID": "E003", "status": "S" }

### 28. Submit the empty claim (paste its ID from request 27)
POST {{svc}}/Claims(PASTE-ID-HERE)/submit
Content-Type: application/json

{}
```

| Request | Result | What it proves |
| --- | --- | --- |
| 16. PATCH status `A` on 006 | `200`, but `"status": "N"` | `@readonly`: the status is ignored |
| 26. Submit 006 | `200`, `"status": "S"`, `submittedAt` filled, EMAIL to Arjun in the terminal | the action and `after submit` |
| 26 again | `409` "… is already submitted or approved" | no double submit |
| 27. Create with `"status": "S"` | `201`, but `"status": "N"` | nobody can create a claim as submitted |
| 28. Submit the empty claim | `400` "Add at least one item before you submit" | the items check in the action |
| 24-style reject of 006, then 26 again | `"status": "R"`, then `"status": "S"` and the reason is `null` | a rejected claim can be fixed and sent again |
| 8. PATCH title of a submitted claim | `400` "is submitted and cannot be changed" | the lock still guards the other fields |

## 7.7 Why do actions move the status, but PATCH doesn't?

After this topic, the same claim gets two different answers:

| Request | Answer | Status after |
| --- | --- | --- |
| `PATCH Claims(006) { "status": "S" }` | `200` | still `N` |
| `POST Claims(006)/submit` | `200` | `S` |

Both say `200`. Only one moves the status. Here's the journey of each:

```
 ① PATCH Claims(006)  { "status": "S", "title": "Bangalore trip" }
        │
        ▼
   ClaimService (front door)
        │  CAP reads the annotations:  status is @readonly
        │  ──► CAP quietly REMOVES "status" from the request
        │      what's left:  { "title": "Bangalore trip" }
        ▼
   before UPDATE handlers  (lock: 006 is New, fine)
        ▼
   Database:  title changed,  status NOT touched  ──►  still N


 ② POST Claims(006)/submit
        │
        ▼
   ClaimService (front door)  event = "submit", no fields to filter
        ▼
   on submit (our code)
        │  checks: status is N or R?  has items?
        │  UPDATE(Claims, ID).with({ status: 'S', submittedAt: now })
        │        ▲
        │        └── straight to the database, @readonly doesn't apply
        ▼
   Database:  status = S  ✓
        ▼
   after submit  ──►  EMAIL to the manager
```

**In one sentence:** `@readonly` is a filter on **input from outside**. A PATCH is input from outside, so `status` is filtered out. The action's `UPDATE` is our own code, already inside, so nothing filters it.

| | PATCH on a field | Action |
| --- | --- | --- |
| Who decides the new status? | the caller (anything they type) | **our code** (only allowed steps) |
| Does `@readonly` filter it? | **yes**, from outside | no, it's inside |
| Business checks | only what `before UPDATE` knows | written for this one step |
| Extra work (date, email) | hard to attach | `on` / `after` of the action |

> **Picture for class:** the status is a train on a track. PATCH would let anyone lift the train and put it anywhere. With `@readonly`, the train can't be lifted. Actions are the **switches** on the track: `submit`, `approve`, `reject`. The train only moves along the switches we built.

**The status flow is now complete, and only actions can move it:**

```
  New ──submit──► Submitted ──approve──► Approved
   ▲                   │
   │                   └────reject────► Rejected
   └──────────(fix, then submit again)──────┘
```

---

**Full `srv/claim-service.js` after Topic 7:**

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

    // the total of a new claim is the sum of its items
    this.before('CREATE', 'Claims', (req) => {
      let total = 0
      for (const item of req.data.items ?? []) {
        total += Number(item.amount)
      }
      req.data.total = total
    })

    // submit: a bound action, the employee sends the claim to the manager
    this.on('submit', 'Claims', async (req) => {
      const { ID } = req.params[0]
      const claim = await SELECT.one.from(Claims).where({ ID })
      if (!claim) {
        return req.reject(404, 'Claim not found')
      }
      if (claim.status !== 'N' && claim.status !== 'R') {
        return req.reject(409, `Claim ${claim.claimNo} is already submitted or approved`)
      }
      const items = await SELECT.from(ClaimItems).where({ claim_ID: ID })
      if (items.length === 0) {
        return req.reject(400, 'Add at least one item before you submit')
      }
      await UPDATE(Claims, ID).with({
        status: 'S',
        submittedAt: new Date().toISOString(),
        rejectReason: null
      })
      return SELECT.one.from(Claims).where({ ID })
    })

    // tell the manager after a claim is submitted
    this.after('submit', 'Claims', async (result, req) => {
      const claim = await SELECT.one.from(Claims)
        .columns('claimNo', 'total', 'employee.name as employee', 'employee.manager.name as manager', 'employee.manager.email as email')
        .where({ ID: req.params[0].ID })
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
- **Keeping the old `after UPDATE` email handler:** no error, but it never fires any more, so no email. Change it to `after submit`.
- **`this.after('submit', …)` with `req.data.ID`:** `req.data` is empty for `submit` (no parameters). The ID is in `req.params[0].ID`.
- **`||` instead of `&&` in the status check:** `status !== 'N' || status !== 'R'` is **always** true, so every submit is refused. Read it out loud: "not New **and** not Rejected".
- **Relying on the `@assert` for the items:** it doesn't run for the `UPDATE` inside the action (tested). Check inside the action.
- **Expecting an error from `@readonly`:** the PATCH still says `200`. Look at the `status` in the response.
- **`SELECT.one` for the items:** you get one item or `undefined`, and `.length` doesn't work. Use `SELECT.from` for a list.

---

[← Topic 6: An action with a parameter, reject(reason)](06-reject-with-reason.md) · [All topics](README.md) · [Next: Topic 8: A function, remainingLimit() →](08-function-remaining-limit.md)
