# Class 5, Topic 6: Saying no with `req.reject` and `req.error`

[← Topic 5: `before`, `on`, `after` and the `req` object](05-before-on-after-req.md) · [All topics](README.md) · [Next: Topic 7: Asking the database, `async`/`await` and `SELECT` →](07-async-await-select.md)


**New terms**
- **`req.reject(...)`:** stop the request **now** with an error. Nothing after it runs, nothing is saved.
- **`req.error(...)`:** note an error and **keep going**, so you can collect several. CAP stops before saving if any were noted.
- **HTTP 400:** the status code for "Bad Request": the user sent something we won't accept.
- **`SELECT`:** read data from the database inside our code. (Today one line; Topic 7 explains it fully.)

---

## 6.1 The pain: a submitted claim can still be changed

Add these requests at the end of `test.http`:

```http
### 8. Change the title of a SUBMITTED claim (CLM-2026-002)
PATCH {{svc}}/Claims(c1000000-0000-4000-8000-000000000002)
Content-Type: application/json

{ "title": "Pune trade fair, changed later" }

### 9. Submit claim CLM-2026-006 (status New -> Submitted)
PATCH {{svc}}/Claims(c1000000-0000-4000-8000-000000000006)
Content-Type: application/json

{ "status": "S" }

### 10. One claim with the same taxi and the same lunch twice
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Delhi customer day",
  "employee_ID": "E003",
  "items": [
    { "expenseDate": "2026-12-10", "category_code": "TAXI",  "description": "Office to client", "amount": 500 },
    { "expenseDate": "2026-12-10", "category_code": "TAXI",  "description": "Office to client", "amount": 500 },
    { "expenseDate": "2026-12-11", "category_code": "MEALS", "description": "Lunch",            "amount": 400 },
    { "expenseDate": "2026-12-11", "category_code": "MEALS", "description": "Lunch",            "amount": 400 }
  ]
}
```

Send **request 8**. Result: `200 OK`. Rahul changed his claim *after* sending it to finance. In real life, finance could approve one amount and pay another.

> **PATCH** means "change some fields of a record". The ID in brackets says which record.

**Why not an annotation?** To know if the claim *was* submitted, we need the **old** status from the database. `@assert` only sees the new data the user sends.

## 6.2 Fix it with `req.reject`

In **`srv/claim-service.js`**, add a first line inside `init()`, and a new handler below the Topic 4 handler:

```js
  init() {
    const { Claims } = this.entities

    // ... Topic 4 handler stays here ...

    // Topic 6: a submitted claim cannot be changed
    this.before('UPDATE', 'Claims', async (req) => {
      const claim = await SELECT.one.from(Claims).where({ ID: req.data.ID })
      if (claim.status === 'S') {
        return req.reject(400, `Claim ${claim.claimNo} is submitted and cannot be changed`)
      }
    })
```

Read it line by line:
- `const { Claims } = this.entities`: get the Claims entity of our service, so we can read from it.
- `this.before('UPDATE', 'Claims', ...)`: before any change to a claim.
- `SELECT.one.from(Claims).where({ ID: req.data.ID })`: read **the one** claim being changed, as it is **now** in the database. `req.data.ID` is the ID from the URL.
- `async` and `await`: "wait for the database to answer". Topic 7 explains why.
- `if (claim.status === 'S')`: the `===` from Topic 2.
- `req.reject(400, '...')`: stop with status 400 and this message.

Send **request 8** again:

```json
{"error":{"message":"Claim CLM-2026-002 is submitted and cannot be changed","code":"400"}}
```

## 6.3 Prove it: New claims can still change, and be submitted

1. Send **request 9**: claim 006 is New, so the change is allowed. Status is now `S`.
2. Change request 8's ID to `...000000000006` and send it: rejected. Claim 006 is now locked too.

The lock looks at the **old** status. That's why submitting (New to Submitted) works, but any change after that is blocked.

## 6.4 Collect several errors with `req.error`

New rule: **the same expense can't appear twice in one claim** (same date, same category). Send **request 10** first: `201 Created`, two taxis and two lunches.

Add this handler below the others:

```js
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
```

How it works:
- `seen` is an empty list. We add each item's "date + category" to it.
- `seen.includes(key)`: have we seen this date and category before? If yes, it's a duplicate.
- `req.error(...)` notes the problem and **keeps looping**, so we find *all* duplicates.
- `req.data.items ?? []`: if the claim has no items, use an empty list instead (so the loop doesn't crash).

**Walk through request 10, one item at a time.** `seen` starts empty:

| Loop | Item | `key` | `seen` before | `seen.includes(key)`? | What happens | `seen` after |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Taxi 500 | `2026-12-10 TAXI` | `[ ]` | no | nothing | `[ 2026-12-10 TAXI ]` |
| 2 | Taxi 500 | `2026-12-10 TAXI` | `[ 2026-12-10 TAXI ]` | **yes** | `req.error` #1 | same + `2026-12-10 TAXI` |
| 3 | Lunch 400 | `2026-12-11 MEALS` | `[ 2026-12-10 TAXI, … ]` | no | nothing | + `2026-12-11 MEALS` |
| 4 | Lunch 400 | `2026-12-11 MEALS` | `[ …, 2026-12-11 MEALS ]` | **yes** | `req.error` #2 | + `2026-12-11 MEALS` |

After the loop, CAP sees **2 errors**, so it stops and saves nothing.

> Real life: it's like a receptionist with a guest list. Each person who walks in, she checks the list. Name already there? "You're already inside!" Then she writes the name down either way.

**Each piece of the code:**

| Code | Meaning | From |
| --- | --- | --- |
| `const seen = []` | an empty list to remember what we've seen | Topic 2: arrays |
| `req.data.items` | the items the user sent with the claim | Topic 5: `req` |
| `?? []` | "if there are no items, use an empty list instead". Without it, a claim with no items would crash the loop. | new |
| `for (const item of ...)` | go through the items one by one | Topic 2: loops |
| `` `${item.expenseDate} ${item.category_code}` `` | glue date and category into one text, like `2026-12-10 TAXI` | Topic 2: backticks |
| `seen.includes(key)` | is this text already in the list? gives `true` or `false` | new |
| `req.error(400, ...)` | note the problem, keep looping | this topic |
| `seen.push(key)` | add this text to the end of the list | new |

**Try it in the online compiler (2 min)**, the same logic without CAP:

```js
const items = [
  { expenseDate: '2026-12-10', category_code: 'TAXI' },
  { expenseDate: '2026-12-10', category_code: 'TAXI' },
  { expenseDate: '2026-12-11', category_code: 'MEALS' }
]
const seen = []
for (const item of items) {
  const key = `${item.expenseDate} ${item.category_code}`
  console.log('checking', key, '| seen so far:', seen)
  if (seen.includes(key)) {
    console.log('  DUPLICATE!')
  }
  seen.push(key)
}
```

Result:

```
checking 2026-12-10 TAXI | seen so far: []
checking 2026-12-10 TAXI | seen so far: [ '2026-12-10 TAXI' ]
  DUPLICATE!
checking 2026-12-11 MEALS | seen so far: [ '2026-12-10 TAXI', '2026-12-10 TAXI' ]
```

> Notice `seen` holds `2026-12-10 TAXI` twice: we `push` every time. It doesn't matter for the check, but a cleaner version would only push when it's new. Good question for the class: "how would you change it?"

Send **request 10** again:

```json
{"error":{"message":"Multiple errors occurred, see details below.","code":"MULTIPLE_ERRORS",
  "details":[
    {"message":"Duplicate: TAXI on 2026-12-10 is claimed twice","code":"400"},
    {"message":"Duplicate: MEALS on 2026-12-11 is claimed twice","code":"400"}
  ]}}
```

Both problems in one answer, and nothing was saved (check with request 7).

## 6.5 `req.reject` or `req.error`?

| | `req.reject` | `req.error` |
| --- | --- | --- |
| What happens | Stops **at once** | Notes the error, **continues** |
| How many messages | One | As many as you find |
| When is it saved? | Never | Never, if any error was noted |
| Use it when | One problem makes the rest pointless (claim is locked) | You check many things and the user should fix all at once (a list of items) |

> Same idea as `MULTIPLE_ERRORS` from Topic 1: users hate fixing one error, sending, and getting the next.

## 6.6 Why this protects the screen too

The rule lives in the **service**, so it applies to every way in: `test.http`, another program calling our API, and the Fiori screen. In Topic 10 we turn on drafts and see these same messages in Fiori.

---

**Full `srv/claim-service.js` after Topic 6:**

```js
import cds from '@sap/cds'

let lastNumber = 6   // the last claim in our sample data is CLM-2026-006

export default class ClaimService extends cds.ApplicationService {
  init() {
    const { Claims } = this.entities

    // Topic 4: give each new claim a number
    this.before('CREATE', 'Claims', (req) => {
      console.log('>>> New claim arriving:', req.data.title)
      lastNumber = lastNumber + 1
      const year = new Date().getFullYear()
      req.data.claimNo = `CLM-${year}-${String(lastNumber).padStart(3, '0')}`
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

    return super.init()
  }
}
```

---

**Common mistakes**
- **Forgetting `await`:** `claim` is a "Promise", not the claim, and `claim.status` is `undefined`. The lock never triggers. (Topic 7 explains this.)
- **`async` missing in front of `(req) =>`:** `await` gives a syntax error and the server won't start.
- **Forgetting `const { Claims } = this.entities`:** "Claims is not defined".
- **Code after `req.reject` without `return`:** use `return req.reject(...)` so it's clear nothing else should run.
- **Expecting `req.error` to stop the loop:** it doesn't. That's the point.
- **Not covered yet:** someone can still change the *items* of a submitted claim directly (PATCH on `ClaimItems`). Good homework.

---

[← Topic 5: `before`, `on`, `after` and the `req` object](05-before-on-after-req.md) · [All topics](README.md) · [Next: Topic 7: Asking the database, `async`/`await` and `SELECT` →](07-async-await-select.md)
