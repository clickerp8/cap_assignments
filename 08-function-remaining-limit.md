# Class 6, Topic 8: A function, remainingLimit()

[← Topic 7: Submit as an action, and lock the status](07-submit-action-lock-status.md) · [All topics](README.md) · [Next: Topic 9: Buttons in Fiori, Submit, Approve, Reject →](09-fiori-buttons.md)

**New terms**
- **Unbound function:** a read-only question that belongs to the whole service, not to one record. Called with GET.
- **Structured type:** a named group of fields, like a small entity without a table. A function can send one back as its answer.
- **Aggregate:** a value the database works out from many rows, such as `sum(amount)`.

---

## 8.1 The need

Company rule: one employee may claim at most **25,000 INR per month**. Before Priya writes a new claim, she wants to ask:

> *"How much can I still claim this month?"*

It's a **question**: it changes nothing. It's not about **one claim**: it's about an employee and a month. So it's an **unbound function** (Topic 4).

## 8.2 Declare it: `srv/claim-service.cds`

Add the type and the function **inside** the service, below the entities:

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

  // what a remainingLimit call sends back
  type LimitInfo {
    employee  : String;
    month     : String;
    used      : Decimal(10, 2);
    limit     : Decimal(10, 2);
    remaining : Decimal(10, 2);
  }

  // unbound function: how much can this employee still claim in this month?
  function remainingLimit(employee : String not null, month : String) returns LimitInfo;
}
```

- `type LimitInfo { … }`: the **shape** of the answer: five fields. There's no table behind it.
- `function remainingLimit(…)`: sits directly in the service, not in an `actions { … }` block. That makes it **unbound**.
- `employee : String not null`: required. `month : String`: optional, like `'2026-12'`. If it's missing, we use this month.
- `returns LimitInfo`: the answer has the shape of our type.

## 8.3 The handler: `srv/claim-service.js`

First, add `Employees` to the first line of `init()`:

```js
    const { Claims, ClaimItems, Employees } = this.entities
```

Then add this above `return super.init()`:

```js
    // remainingLimit: an unbound function, it only reads
    this.on('remainingLimit', async (req) => {
      const MONTHLY_LIMIT = 25000
      const { employee } = req.data
      const month = req.data.month ?? new Date().toISOString().slice(0, 7)   // like '2026-12'

      const person = await SELECT.one.from(Employees).where({ ID: employee })
      if (!person) {
        return req.reject(404, `Employee ${employee} not found`)
      }

      const result = await SELECT.one.from(ClaimItems)
        .columns('sum(amount) as used')
        .where({
          'claim.employee_ID': employee,
          'claim.status': { '!=': 'R' },
          expenseDate: { like: `${month}-%` }
        })
      const used = Number(result.used ?? 0)

      return {
        employee: person.name,
        month,
        used,
        limit: MONTHLY_LIMIT,
        remaining: Math.max(MONTHLY_LIMIT - used, 0)
      }
    })
```

Read it piece by piece:
- `this.on('remainingLimit', async (req) => …)`: **no entity name**, because the function is unbound.
- `req.data`: the parameters, `employee` and `month`, just like `reason` in Topic 6.
- `new Date().toISOString().slice(0, 7)`: today as text, `'2026-12-19T…'`, and the first 7 characters: `'2026-12'`.
- `.columns('sum(amount) as used')`: the **database** adds up the amounts and sends back one number. No loop needed.
- `.where({ … })`: three conditions, all must be true:
  - `'claim.employee_ID': employee`: items of this employee's claims (a path through the association).
  - `'claim.status': { '!=': 'R' }`: `!=` means "not equal". A rejected claim doesn't use up the limit.
  - `expenseDate: { like: '2026-12-%' }`: dates that start with this month. `%` means "anything after".
- `result.used ?? 0`: an employee with no items gets `null` from `sum`, so we use 0.
- `Math.max(…, 0)`: the larger of the two numbers, so `remaining` never goes below 0.

**How does `??` work?** `??` is called the **nullish coalescing** operator. In plain words:

> `A ?? B` means: "use **A**, but if A is **empty** (`null` or `undefined`), use **B** instead."

| Expression | Result | Why |
| --- | --- | --- |
| `'2026-11' ?? '2026-12'` | `'2026-11'` | the left side has a value, so use it |
| `undefined ?? '2026-12'` | `'2026-12'` | left side is missing, so use the right |
| `null ?? 0` | `0` | left side is null, so use the right |
| `0 ?? 25000` | `0` | **0 is a value**, not empty, so keep it |
| `'' ?? 'x'` | `''` | an empty text is also a value |

In our function it's used twice:

```js
const month = req.data.month ?? new Date().toISOString().slice(0, 7)
```
- Request 30 sends `month='2026-11'` → `req.data.month` is `'2026-11'` → we use it.
- Request 31 sends no month → `req.data.month` is `undefined` → we use today's month, `'2026-12'`.

```js
const used = Number(result.used ?? 0)
```
- Priya has items → `result.used` is `27050` → we use it.
- Arjun (all rejected) has no items to add up → SQL `sum` gives `null` → we use `0`.

**`??` vs `||`:** `||` also gives a fallback, but it treats `0` and `''` as empty too. `0 || 25000` gives `25000`: wrong if someone really used 0. That's why we use `??` for numbers. You've seen it before in `req.data.items ?? []` (a claim with no items gets an empty list).
- `return { … }`: an object with the five fields of `LimitInfo`. That's the answer.

> **Function = read only.** There's no `UPDATE` and no `INSERT` here, and there must never be one. If it changes data, it's an action.

## 8.4 Prove it

Save (fresh data). Add to `test.http`:

```http
### 29. How much can Priya still claim in December?
GET {{svc}}/remainingLimit(employee='E002',month='2026-12')

### 30. And in November?
GET {{svc}}/remainingLimit(employee='E002',month='2026-11')

### 31. Rahul, this month (no month given)
GET {{svc}}/remainingLimit(employee='E003')

### 32. Same question, as query options
GET {{svc}}/remainingLimit?employee=E003&month=2026-12

### 33. An employee who doesn't exist
GET {{svc}}/remainingLimit(employee='E009')
```

| Request | Result | Why |
| --- | --- | --- |
| 29. Priya, Dec | `used: 27050`, `remaining: 0` | claim 005 (Chennai) is 27,050: she's already over |
| 30. Priya, Nov | `used: 17500`, `remaining: 7500` | claim 001 (Mumbai) |
| 31. Rahul, this month | `month: "2026-12"`, `used: 3400`, `remaining: 21600` | claims 002 (2,450) + 006 (950) |
| 32. Query options | same as 31 | CAP accepts both forms |
| 33. E009 | `404` Employee E009 not found | our check |
| `remainingLimit()` | `400 ASSERT_MANDATORY`, target `employee` | `not null` |

**The rejected rule:** reject Rahul's claim 002 (request 24), then send 31 again: `used: 950`, `remaining: 24050`. The rejected 2,450 doesn't count any more. Arjun's December is `used: 0` for the same reason: his team lunch (003) was rejected.

**A function can't be POSTed:** change request 31 to `POST`: `405 Method Not Allowed`.

> Note the quotes: in the bracket form, OData wants text in single quotes: `employee='E002'`. In the query option form, no quotes.

## 8.5 Use it in a rule? (homework)

Today the function only **answers**. The next step is to **use** the same check in `submit`: refuse a submit that would go over 25,000. That's in the homework (Topic 12).

---

**Full `srv/claim-service.js` after Topic 8:**

```js
import cds from '@sap/cds'

export default class ClaimService extends cds.ApplicationService {
  init() {
    const { Claims, ClaimItems, Employees } = this.entities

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

    // remainingLimit: an unbound function, it only reads
    this.on('remainingLimit', async (req) => {
      const MONTHLY_LIMIT = 25000
      const { employee } = req.data
      const month = req.data.month ?? new Date().toISOString().slice(0, 7)   // like '2026-12'

      const person = await SELECT.one.from(Employees).where({ ID: employee })
      if (!person) {
        return req.reject(404, `Employee ${employee} not found`)
      }

      const result = await SELECT.one.from(ClaimItems)
        .columns('sum(amount) as used')
        .where({
          'claim.employee_ID': employee,
          'claim.status': { '!=': 'R' },
          expenseDate: { like: `${month}-%` }
        })
      const used = Number(result.used ?? 0)

      return {
        employee: person.name,
        month,
        used,
        limit: MONTHLY_LIMIT,
        remaining: Math.max(MONTHLY_LIMIT - used, 0)
      }
    })

    return super.init()
  }
}
```

---

**Common mistakes**
- **`this.on('remainingLimit', 'Claims', …)`:** the function is unbound, so it has no entity. Leave `'Claims'` out.
- **Leaving out the quotes:** `remainingLimit(employee=E002)` happens to work in CAP 10.2.3 (tested), but standard OData needs `'…'` around text. Other tools (and Fiori) expect the quotes, so always write them.
- **Forgetting `Employees` in `this.entities`:** "Employees is not defined", and the server can stop (Topic 5).
- **`SELECT.from` instead of `SELECT.one.from`:** you get a list `[ { used: … } ]`, so `result.used` is `undefined` and every answer is 25,000.
- **Changing data in a function** ("let's also save the check"): don't. A GET must be safe to call again and again.
- **Note for later:** `like` on a date works on SQLite. When we move to SAP HANA (Class 8), we'll compare with a date range instead.

---

[← Topic 7: Submit as an action, and lock the status](07-submit-action-lock-status.md) · [All topics](README.md) · [Next: Topic 9: Buttons in Fiori, Submit, Approve, Reject →](09-fiori-buttons.md)
