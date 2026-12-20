# Class 6, Topic 0: The starter project (end of Class 5, Topic 8)

[All topics](README.md) · [Next: Topic 1: Recap, the handlers we built in Class 5 →](01-recap-handlers.md)

**New terms**
- **Starter project:** a ready-made project that everyone starts from, so class time goes to the new topic.
- **End state:** how the project looks at the end of a topic. Today's starter is the end state of Class 5, Topic 8.

---

## 0.1 Which way to start?

| Your Class 5 project... | Do this |
| --- | --- |
| runs and has all handlers up to Topic 8 | Keep it. Check it with step 0.5. |
| is broken, or you missed class | **Option A:** fix it with steps 0.3 and 0.4 (replace two files) |
| doesn't exist | **Option B:** build the Class 5 starter first (step 0.2), then steps 0.3 to 0.5 |

## 0.2 Only if you have no project: build the Class 5 starter

Follow **Class 5, Topic 0** (`classes/unit-05/learner/00-setup.md`), steps 0.1 to 0.7. It gives you:
- `db/schema.cds` (Employees, Categories, Claims, ClaimItems),
- the four CSV files with sample data,
- `srv/claim-service.cds`, `srv/annotations.cds`,
- `test.http` with requests 1 to 6.

Then come back here.

## 0.3 The rules as annotations: `srv/constraints.cds`

Create (or replace) **`srv/constraints.cds`**. This is the end state of Class 5, Topic 1.

```cds
using { ClaimService } from './claim-service';

annotate ClaimService.ClaimItems with {

  amount @assert: (case
    when amount <= 0             then 'Amount must be more than zero'
    when amount > category.limit then 'Amount is over the limit for this category'
  end);

  expenseDate @assert: (case
    when expenseDate > $now then 'Expense date cannot be in the future'
  end);

};

annotate ClaimService.Claims with {

  status @assert: (case
    when status = 'S' and not exists items then 'Add at least one item before you submit'
  end);

};
```

## 0.4 The handlers: `srv/claim-service.js`

Create (or replace) **`srv/claim-service.js`**. This is the end state of Class 5, Topic 8: four "check" handlers in `before`, one "act" handler in `after`.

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

## 0.5 The test file: `test.http`

Replace **`test.http`** with this. Requests 1 to 12 are the ones from Class 5.

```http
@server = http://localhost:4004
@svc = {{server}}/odata/v4/claim

### 1. Read all claims with their items
GET {{svc}}/Claims?$expand=items

### 2. A good claim: this one SHOULD be saved
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Hyderabad client visit",
  "employee_ID": "E002",
  "items": [
    { "expenseDate": "2026-12-12", "category_code": "TAXI", "description": "Airport to client", "amount": 1400 }
  ]
}

### 3. BAD: amount is 0
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Zero taxi",
  "employee_ID": "E003",
  "items": [
    { "expenseDate": "2026-12-12", "category_code": "TAXI", "description": "Taxi", "amount": 0 }
  ]
}

### 4. BAD: the date is in the future
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Future hotel",
  "employee_ID": "E003",
  "items": [
    { "expenseDate": "2030-01-15", "category_code": "HOTEL", "description": "Hotel, 1 night", "amount": 5000 }
  ]
}

### 5. BAD: dinner of 3,500 is over the Meals limit of 2,000
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Big dinner",
  "employee_ID": "E002",
  "items": [
    { "expenseDate": "2026-12-12", "category_code": "MEALS", "description": "Dinner", "amount": 3500 }
  ]
}

### 6. BAD: submitted with no items
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Empty claim",
  "employee_ID": "E002",
  "status": "S"
}

### 7. Short list: number, title, total
GET {{svc}}/Claims?$select=claimNo,title,total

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

### 12. Priya submits CLM-2026-005
PATCH {{svc}}/Claims(c1000000-0000-4000-8000-000000000005)
Content-Type: application/json

{ "status": "S" }
```

## 0.6 Prove it

```bash
npm install
cds watch
```

In the terminal, look for `impl: 'srv/claim-service.js'` under `serving ClaimService`. No `impl` line? The file name or folder is wrong.

Send these requests in `test.http`, top to bottom. `cds watch` keeps the data in memory, so save a file (or restart) to start again with fresh data.

| Request | Expected result | Which Class 5 topic |
| --- | --- | --- |
| 7. Short list | `200`, 6 claims CLM-2026-001 to 006 | Starter |
| 2. Good claim | `201`, `"claimNo": "CLM-2026-007"` | Topic 7: claim number |
| 3. Amount 0 | `400` Amount must be more than zero | Topic 1: `@assert` |
| 8. Change a submitted claim | `400` Claim CLM-2026-002 is submitted and cannot be changed | Topic 6: lock |
| 11. Chennai again | `400` `MULTIPLE_ERRORS` with two "already claimed in CLM-2026-005" | Topic 7: SELECT |
| 12. Priya submits 005 | `200`, and the terminal prints the EMAIL to Arjun Mehta | Topic 8: notify |

All six match? You're ready for Class 6.

> Look at the response of request 2: `"total": null` and `"submittedAt": null`. That's not a bug in your copy. It's what Topic 2 fixes.

---

**Common mistakes**
- **Old handlers from Class 5 Topic 5 still in the file** (`before READ`, `on READ`, `after READ`, `'*'`). Titles show "(big)" and the terminal is full of logs. Replace the whole file with 0.4.
- **Two copies of the claim-number handler** (the Topic 4 one with `let lastNumber = 6` and the Topic 7 one). You get odd numbers. Keep only the Topic 7 one.
- **Request 12 gives `400` "is submitted"**: you already sent it once. Save any file so `cds watch` restarts with fresh data.
- **No email in the terminal**: look in the `cds watch` terminal, not in the `test.http` response.
- **`Cannot use import statement outside a module`**: `package.json` is missing `"type": "module"`. Add it under `"version"`.

---

[All topics](README.md) · [Next: Topic 1: Recap, the handlers we built in Class 5 →](01-recap-handlers.md)
