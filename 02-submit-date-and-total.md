# Class 6, Topic 2: Code that fills in values, submit date and total

[← Topic 1: Recap, the handlers we built in Class 5](01-recap-handlers.md) · [All topics](README.md) · [Next: Topic 3: The pain, approving a claim with PATCH →](03-the-pain-approve-by-patch.md)

**New terms**
- **Derived value:** a value the system works out from other data, such as a total from the items. The user should never type it.
- **Timestamp:** a date and time, such as `2026-12-19T13:42:13.069Z`. The `Z` means UTC time.
- **ISO format:** the standard way to write dates as text: year-month-day, then the time.

---

## 2.1 The pain

Send **request 2** (a new claim). Look at the response:

```json
"submittedAt": null,
"total": null,
```

Nobody fills them. Worse, a user could send `"total": 99999` with a 1,400 taxi, and finance would see 99,999.

Remember the rule "check with annotations, act with code": these are two more "acts". **Fill values automatically.**

## 2.2 The submit date

In `srv/claim-service.js`, add this **above** the Topic 8 handler ("tell the manager"):

```js
    // fill the submit date when a claim is submitted
    this.before('UPDATE', 'Claims', (req) => {
      if (req.data.status === 'S') {
        req.data.submittedAt = new Date().toISOString()
      }
    })
```

- `new Date()`: right now.
- `.toISOString()`: as standard text, like `2026-12-19T13:42:13.069Z`.
- We put it into `req.data`, in `before`, so CAP saves it together with the status. It's the same trick as the claim number.

**Prove it:** send **request 9** (submit claim 006):

```json
"status": "S",
"submittedAt": "2026-12-19T13:42:13.069Z"
```

> There are now two `before UPDATE` handlers: the lock and this one. They run in the order they appear in the file. If the lock rejects, this one never runs.

## 2.3 The total

Add this below the submit date handler:

```js
    // the total of a new claim is the sum of its items
    this.before('CREATE', 'Claims', (req) => {
      let total = 0
      for (const item of req.data.items ?? []) {
        total += Number(item.amount)
      }
      req.data.total = total
    })
```

This is the `for … of` loop we know, now with real data from `req.data.items`.
- `let total = 0`: a running total. `let`, because it changes.
- `?? []`: "if there are no items, use an empty list". So the loop doesn't crash.
- `req.data.total = total`: we **overwrite** whatever the user sent.

**Why `Number(...)`?** Amounts can arrive as **text**. Fiori, for example, sends decimals like `"650.50"`. Without `Number`, JavaScript glues text together:

| Items | Without `Number` | With `Number` |
| --- | --- | --- |
| `1400`, `"650.50"` | `"01400650.50"` | `2050.5` |

**Prove it:** add these two requests at the end of `test.http`:

```http
### 13. Total from mixed amounts (number and text)
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Hyderabad client visit",
  "employee_ID": "E002",
  "items": [
    { "expenseDate": "2026-12-12", "category_code": "TAXI",  "description": "Airport to client", "amount": 1400 },
    { "expenseDate": "2026-12-12", "category_code": "MEALS", "description": "Lunch",             "amount": "650.50" }
  ]
}

### 14. Submit the new claim (paste its ID from request 13)
PATCH {{svc}}/Claims(PASTE-ID-HERE)
Content-Type: application/json

{ "status": "S" }
```

Save any file first, so `cds watch` restarts with fresh data. Then:

| Step | Result |
| --- | --- |
| Send request 13 | `201`, `"claimNo": "CLM-2026-007"`, `"total": "2050.50"`, `"submittedAt": null` |
| Copy the `ID` into request 14, send it | `200`, `"status": "S"`, `"submittedAt"` is filled |
| Look at the `cds watch` terminal | EMAIL to Arjun Mehta, "CLM-2026-007 for **2050.50** INR" |

> The manager email now shows the real total. Two handlers we wrote at different times work together.

**Try to cheat:** add `"total": 99999,` under `"employee_ID"` in request 13. Save a file (fresh data) and send it. The total is still `2050.50`.

**No items?** Send a claim with only a title and `employee_ID`. The total is `0.00`, thanks to `?? []`.

## 2.4 The honest limit

Our total is calculated **only when the claim is created**. Someone could later add, change or delete an item directly (`POST` / `PATCH` / `DELETE` on `ClaimItems`). Then the total is out of date. Fixing that is part of today's homework (Topic 12).

> Why not a calculated field like `total = sum(items.amount)` in the model? We tested it: in CAP 10.2.3 it breaks list reads (only one claim comes back). So we store the total and fill it with code.

---

**Full `srv/claim-service.js` after Topic 2:**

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

    return super.init()
  }
}
```

---

**Common mistakes**
- **Forgetting `Number(...)`:** the total becomes glued text like `"01400650.50"`, and the save may fail.
- **Setting `submittedAt` in `after`:** too late, the data is already saved.
- **`const total = 0`:** "Assignment to constant variable" in the loop. A running total needs `let`.
- **Putting the new handlers after `return super.init()`:** they never run, and there's no error.
- **Request 14 gives `404`:** you didn't paste the ID, or you restarted after request 13 (the new claim is gone). Send 13 again and copy the new ID.
- **The time looks wrong by 5:30 hours:** `toISOString()` is UTC (the `Z`). India is UTC+5:30. Fiori shows it in local time.

---

[← Topic 1: Recap, the handlers we built in Class 5](01-recap-handlers.md) · [All topics](README.md) · [Next: Topic 3: The pain, approving a claim with PATCH →](03-the-pain-approve-by-patch.md)
