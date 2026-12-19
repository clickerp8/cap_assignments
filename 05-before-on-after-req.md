# Class 5, Topic 5: `before`, `on`, `after` and the `req` object

[← Topic 4: Our first event handler, numbering new claims](04-first-event-handler.md) · [All topics](README.md) · [Next: Topic 6: Saying no with `req.reject` and `req.error` →](06-reject-and-error.md)


**New terms**
- **`before`:** runs before the work. Use it to check or change the input.
- **`on`:** does the actual work, such as reading from the database. CAP has a built-in `on` for every entity.
- **`after`:** runs after the work, with the result in hand. Use it to change what the user gets back.
- **`next()`:** inside `on`, it means "now do what CAP normally does".

---

## 5.1 The picture

Think of a parcel at the post office:

| Phase | Post office | CAP |
| --- | --- | --- |
| `before` | The counter checks the address and weight | Check or change `req.data` |
| `on` | The parcel is sent | CAP reads or writes the database |
| `after` | You get a receipt | Change the result before the user sees it |

## 5.2 The shape of every handler

Every handler has the same shape:

```js
this.before( 'CREATE',  'Claims',  (req) => { ... } )
//   |         |          |          |
//   phase     event      entity     the function CAP will call
```

| Part | What you write | Examples |
| --- | --- | --- |
| `this` | our service, ClaimService | always `this` |
| phase | **when** to run | `before`, `on`, `after` |
| event | **which action** | `'CREATE'`, `'READ'`, `'UPDATE'`, `'DELETE'`, or `'*'` for all |
| entity | **which table** | `'Claims'`, `'ClaimItems'` |
| function | **what to do**: an arrow function (Topic 2) | `(req) => { ... }` |

**What goes in the brackets `( )` of the function?** These are the **parameters**: the things CAP hands to our function when it calls it. We choose the names, but CAP decides the order:

| Phase | CAP hands us | We write |
| --- | --- | --- |
| `before` | 1. the request | `(req) => { ... }` |
| `on` | 1. the request, 2. a "do the normal work" function | `async (req, next) => { ... }` |
| `after` | 1. the **result**, 2. the request | `(claims, req) => { ... }` |

> In `after`, the result comes **first**, because that's what `after` is about: the answer. We call it `claims` because a READ of Claims returns a list of claims. You could call it `result` or `rows`: the name is your choice, the position is not.
>
> `async` in front of `on` means the function will *wait* for something (here, the database). We explain it properly in Topic 7.

**Where handlers go:** always inside `init() { ... }`, and above `return super.init()`.

## 5.3 Hands-on: see the order

In **`srv/claim-service.js`**, add these three handlers inside `init()`, **below** the Topic 4 handler and **above** `return super.init()`:

```js
    // Topic 5 demo: the order of the three phases
    this.before('READ', 'Claims', (req) => {
      console.log('1. before READ')
    })

    this.on('READ', 'Claims', async (req, next) => {
      console.log('2. on READ')
      return next()
    })

    this.after('READ', 'Claims', (claims, req) => {
      console.log('3. after READ, rows:', claims.length)
    })
```

Your whole file should now look like this. **Keep the Topic 4 handler:**

```js
import cds from '@sap/cds'

let lastNumber = 6   // the last claim in our sample data is CLM-2026-006

export default class ClaimService extends cds.ApplicationService {
  init() {

    // Topic 4: give each new claim a number
    this.before('CREATE', 'Claims', (req) => {
      console.log('>>> New claim arriving:', req.data.title)
      lastNumber = lastNumber + 1
      const year = new Date().getFullYear()
      req.data.claimNo = `CLM-${year}-${String(lastNumber).padStart(3, '0')}`
    })

    // Topic 5 demo: the order of the three phases
    this.before('READ', 'Claims', (req) => {
      console.log('1. before READ')
    })

    this.on('READ', 'Claims', async (req, next) => {
      console.log('2. on READ')
      return next()
    })

    this.after('READ', 'Claims', (claims, req) => {
      console.log('3. after READ, rows:', claims.length)
    })

    return super.init()
  }
}
```

Send **request 1** in `test.http` (read all claims). The terminal shows:

```
1. before READ
2. on READ
3. after READ, rows: 6
```

Always in this order: **before, on, after**.

- In `on`, `return next()` hands the work back to CAP. Without it, CAP never reads the database.
- In `after`, the **first** parameter is the result (`claims`), and `req` comes second.

## 5.4 Hands-on: change the result in `after`

Replace the `after` handler with:

```js
    this.after('READ', 'Claims', (claims, req) => {
      console.log('3. after READ, rows:', claims.length)
      for (const claim of claims) {
        if (claim.total > 25000) {
          claim.title = claim.title + ' (big)'
        }
      }
    })
```

To see all 6 claims on one screen, add this request at the end of `test.http` and send it:

```http
### 7. Short list: number, title, total
GET {{svc}}/Claims?$select=claimNo,title,total
```

Claim CLM-2026-005 (the 5th one) now shows:

```json
"title": "Client visit Chennai (big)"
```

This is the `for … of` loop and `if` from Topic 2. We changed only what the user **sees**: the database still says "Client visit Chennai".

## 5.5 Hands-on: look inside `req`

Add one more handler. `'*'` means "every event":

```js
    this.before('*', 'Claims', (req) => {
      console.log('event:', req.event, '| user:', req.user.id)
    })
```

Send request 2 (create a claim). The terminal shows:

```
>>> New claim arriving: Hyderabad client visit
event: CREATE | user: anonymous
1. before READ
event: READ | user: anonymous
2. on READ
3. after READ, rows: 1
```

> Two `before` handlers on the same event run in the order you wrote them in the file.

| Property | What it holds |
| --- | --- |
| `req.event` | The event: `CREATE`, `READ`, `UPDATE`, `DELETE` |
| `req.data` | The data the user sent |
| `req.user.id` | Who sent it. `anonymous` for now; real users come in Class 7 |

**Surprise:** a CREATE is followed by a READ. CAP reads the new claim back so it can send it in the response.

## 5.6 Clean up

Delete the four Topic 5 demo handlers. Keep only the Topic 4 handler (the claim number). These demos were only to see the order.

---

**Common mistakes**
- **An `on` handler without `return next()`:** the result is empty, because CAP's normal read never runs.
- **Changing `req.data` in `after`:** too late, the data is already saved. Use `before`.
- **Expecting `after` changes in the database:** they change only the response.
- **Writing `(req, claims)` in `after`:** the order is `(result, req)`. `claims.length` then shows `undefined`.
- **No `>>> New claim arriving` line and `"claimNo": null` after a CREATE:** the Topic 4 handler is missing from the file. Compare with the full file in 5.3.
- **Thinking `before READ` gets `req.data` with rows:** for a READ, there are no rows yet. The rows only exist in `after`.
- **No logs, or your changes don't show up:** an older `cds watch` is still running in another terminal and answering on port 4004, or you're looking at the wrong terminal. Stop every terminal with `Ctrl + C` and run `cds watch` once, inside `expense-claims`.

---

[← Topic 4: Our first event handler, numbering new claims](04-first-event-handler.md) · [All topics](README.md) · [Next: Topic 6: Saying no with `req.reject` and `req.error` →](06-reject-and-error.md)
