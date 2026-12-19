# Class 5, Topic 7: Asking the database, `async`/`await` and `SELECT`

[← Topic 6: Saying no with `req.reject` and `req.error`](06-reject-and-error.md) · [All topics](README.md) · [Next: Topic 8: Acting after the save, tell the manager →](08-tell-the-manager.md)


**New terms**
- **Asynchronous (async):** something that answers *later*, such as the database. JavaScript doesn't stop and wait by itself.
- **`await`:** "wait here until the answer arrives". It only works inside a function marked `async`.
- **Promise:** an "I'll answer later" ticket. Without `await`, you hold the ticket, not the answer.
- **`SELECT`:** CAP's way to read from the database in JavaScript. It's like SQL, written with dots.

---

## 7.1 Why `await`? Break the lock from Topic 6

In the Topic 6 lock handler, **remove `await`** and add one `console.log`:

```js
    this.before('UPDATE', 'Claims', async (req) => {
      const claim = SELECT.one.from(Claims).where({ ID: req.data.ID })   // no await!
      console.log('claim is', claim)
      if (claim.status === 'S') {
        return req.reject(400, `Claim ${claim.claimNo} is submitted and cannot be changed`)
      }
    })
```

Send **request 8** (change submitted claim 002): `200 OK`, **the lock is gone**. The terminal shows:

```
claim is cds.ql {
  SELECT: {
    one: true,
    from: { ref: [ 'ClaimService.Claims' ] },
    ...
```

`claim` is not the claim. It's the **query**, the question we wanted to ask. Without `await`, JavaScript didn't wait for the answer, so `claim.status` is `undefined`, and `undefined === 'S'` is false.

> Real life: you order coffee and get a token. Without `await`, you try to drink the token.

**Put `await` back** and remove the `console.log`. Send request 8 again: rejected. The lock works.

| | Without `await` | With `await` |
| --- | --- | --- |
| `claim` holds | the query (a "ticket") | the claim from the database |
| `claim.status` | `undefined` | `'S'` |
| The lock | silently broken, **no error** | works |

**Rule:** every `SELECT` (and `INSERT`, `UPDATE`, `DELETE`) needs `await`, and the handler needs `async`.

## 7.2 `SELECT` piece by piece

| Piece | Meaning | SQL |
| --- | --- | --- |
| `SELECT.from(Claims)` | read many rows | `SELECT * FROM Claims` |
| `SELECT.one.from(Claims)` | read one row (or `undefined` if none) | `... LIMIT 1` |
| `.columns('claimNo', 'title')` | only these fields | `SELECT claimNo, title` |
| `.where({ status: 'S' })` | only rows that match | `WHERE status = 'S'` |
| `.where({ claimNo: { like: 'CLM-2026-%' } })` | text pattern, `%` = anything | `WHERE claimNo LIKE 'CLM-2026-%'` |
| `.orderBy('claimNo desc')` | sort, highest first | `ORDER BY claimNo DESC` |

> SAP pros: it reads like ABAP Open SQL, `SELECT SINGLE ... WHERE ... ORDER BY`.

## 7.3 Fix Topic 4: read the last number from the database

Replace the **Topic 4 handler** and **delete** the line `let lastNumber = 6` at the top:

```js
    // Topic 7: give each new claim the next number, read from the database
    this.before('CREATE', 'Claims', async (req) => {
      const year = new Date().getFullYear()
      const last = await SELECT.one.from(Claims)
        .columns('claimNo')
        .where({ claimNo: { like: `CLM-${year}-%` } })
        .orderBy('claimNo desc')
      console.log('>>> Last claim in the database:', last)
      const lastNumber = last ? Number(last.claimNo.slice(-3)) : 0
      req.data.claimNo = `CLM-${year}-${String(lastNumber + 1).padStart(3, '0')}`
    })
```

New pieces:
- The `SELECT` reads the **highest** claim number of this year.
- `last.claimNo.slice(-3)`: the last 3 characters, `'006'` from `'CLM-2026-006'`.
- `Number(...)`: turn the text `'006'` into the number `6` (Topic 2: numbers as text).
- `last ? ... : 0`: "if we found one, use its number, otherwise 0". The first claim of a new year gets 001.

Send **request 2** twice:

```
>>> Last claim in the database: { claimNo: 'CLM-2026-006' }
>>> Last claim in the database: { claimNo: 'CLM-2026-007' }
```

and the responses give `CLM-2026-007`, then `CLM-2026-008`. Now the number comes from the **data**, not from memory, so a restart can't cause duplicates.

## 7.4 Duplicates across claims

Topic 6 caught the same taxi twice **in one claim**. But Priya could put her Chennai hotel in a **new** claim. Add to `test.http`:

```http
### 11. Priya claims her Chennai hotel and dinner again (already in CLM-2026-005)
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Chennai again",
  "employee_ID": "E002",
  "items": [
    { "expenseDate": "2026-12-14", "category_code": "HOTEL", "description": "Hotel", "amount": 7000 },
    { "expenseDate": "2026-12-15", "category_code": "MEALS", "description": "Dinner", "amount": 1850 }
  ]
}
```

Send it: `201 Created`. Paid twice! Add `ClaimItems` to the first line of `init()`:

```js
    const { Claims, ClaimItems } = this.entities
```

and this handler:

```js
    // Topic 7: no expense claimed again in another claim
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
```

Read it as a sentence: "For each new item, look for an existing item with the **same date**, **same category**, from the **same employee**. If found, note an error that names the old claim."

- `'claim.employee_ID'`: a **path**. Go from the item to its claim, then to the claim's employee (paths from Class 2).
- `'claim.claimNo as claimNo'`: fetch the claim number through the same path, so the message can name it.

Send **request 11** again:

```json
{"error":{"message":"Multiple errors occurred, see details below.","code":"MULTIPLE_ERRORS",
  "details":[
    {"message":"HOTEL on 2026-12-14 is already claimed in CLM-2026-005","code":"400"},
    {"message":"MEALS on 2026-12-15 is already claimed in CLM-2026-005","code":"400"}
  ]}}
```

**Prove it's per employee:** change `employee_ID` to `"E003"` (Rahul) and send. It's saved: Rahul's hotel is a different expense.

> Why not `@assert`? It would need to search **other claims** of the same employee. Possible in theory, but hard to read. This code reads like the business rule.

---

**Full `srv/claim-service.js` after Topic 7:**

```js
import cds from '@sap/cds'

export default class ClaimService extends cds.ApplicationService {
  init() {
    const { Claims, ClaimItems } = this.entities

    // Topic 7: give each new claim the next number, read from the database
    this.before('CREATE', 'Claims', async (req) => {
      const year = new Date().getFullYear()
      const last = await SELECT.one.from(Claims)
        .columns('claimNo')
        .where({ claimNo: { like: `CLM-${year}-%` } })
        .orderBy('claimNo desc')
      console.log('>>> Last claim in the database:', last)
      const lastNumber = last ? Number(last.claimNo.slice(-3)) : 0
      req.data.claimNo = `CLM-${year}-${String(lastNumber + 1).padStart(3, '0')}`
    })

    // Topic 6: a submitted claim cannot be changed
    this.before('UPDATE', 'Claims', async (req) => {
      const claim = await SELECT.one.from(Claims).where({ ID: req.data.ID })
      if (claim.status === 'S') {
        return req.reject(400, `Claim ${claim.claimNo} is submitted and cannot be changed`)
      }
    })

    // Topic 6: no duplicate expenses inside one claim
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

    // Topic 7: no expense claimed again in another claim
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

    return super.init()
  }
}```

---

**Common mistakes**
- **Missing `await`:** no error, the check just silently does nothing (7.1). The most dangerous bug of the day.
- **`await` in a function without `async`:** "await is only valid in async functions". The server doesn't start.
- **Keeping `let lastNumber = 6` at the top:** now there are two `lastNumber`s. Delete the old one.
- **`SELECT.from` instead of `SELECT.one.from`:** you get a list, so `last.claimNo` is `undefined`.
- **`claimNo.slice(-3)` without `Number(...)`:** `'006' + 1` gives `'0061'` (text glue, Topic 2).
- **Forgetting `ClaimItems` in `const { Claims, ClaimItems } = this.entities`:** "ClaimItems is not defined".
- **A rejected request "uses up" no number:** nothing was saved, so the next good claim gets the next free number. That's correct.

---

[← Topic 6: Saying no with `req.reject` and `req.error`](06-reject-and-error.md) · [All topics](README.md) · [Next: Topic 8: Acting after the save, tell the manager →](08-tell-the-manager.md)
