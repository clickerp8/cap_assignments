# Class 5, Topic 0: Set up the starter project

[All topics](README.md) · [Next: Topic 1: The pain, and what annotations can fix →](01-the-pain-and-assert.md)

You can download `class-05-starter.zip` and skip to step 0.8, or type it yourself with the steps below.

**New terms**
- **Starter project:** a ready-made project that we all start from, so class time goes to the new topic.
- **CSV file:** a text file of rows, with values separated by `;`. CAP loads it as sample data.
- **Composition:** a "made of" link. A claim is made of its items; delete the claim and its items go too.

## The story

Employees of a sales company claim money back for trips: taxi, hotel, meals, flights. A claim has a header (who, what, status) and items (one line per expense). Finance checks the claims.

| Table | What it holds |
| --- | --- |
| Employees | 5 people. Arjun manages Priya and Rahul. Neha manages Kavya. |
| Categories | Taxi, Meals, Hotel, Flight, Office supplies, each with a limit per item |
| Claims | 6 claims: New, Submitted, Approved, Rejected |
| ClaimItems | 11 expense lines |

## 0.1 Create the project

```bash
cds init expense-claims --nodejs
cd expense-claims
code .
```

> `package.json` now says `"type": "module"`. This means our JavaScript files will use `import`, not `require`. We'll come back to this in Topic 3.

## 0.2 The data model: `db/schema.cds`

```cds
namespace expenses;

using { cuid, managed } from '@sap/cds/common';

// N = New, S = Submitted, A = Approved, R = Rejected
type ClaimStatus : String(1) enum {
  New       = 'N';
  Submitted = 'S';
  Approved  = 'A';
  Rejected  = 'R';
}

entity Employees {
  key ID         : String(10);
      name       : String(100) @mandatory;
      email      : String(100);
      department : String(50);
      manager    : Association to Employees;
}

entity Categories {
  key code  : String(10);
      name  : String(50);
      limit : Decimal(10, 2);   // highest amount allowed for one item, in INR
}

entity Claims : cuid, managed {
  claimNo     : String(20);     // filled by code in Topic 4
  title       : String(100) @mandatory;
  employee    : Association to Employees;
  status      : ClaimStatus default 'N';
  submittedAt : Timestamp;      // filled by code in Topic 9
  total       : Decimal(10, 2); // filled by code in Topic 9
  items       : Composition of many ClaimItems on items.claim = $self;
}

entity ClaimItems : cuid {
  claim       : Association to Claims;
  expenseDate : Date;
  category    : Association to Categories;
  description : String(200);
  amount      : Decimal(10, 2);
}
```

> `claimNo`, `submittedAt` and `total` are empty for new claims. Later topics fill them with code.

## 0.3 The service: `srv/claim-service.cds`

```cds
using { expenses as db } from '../db/schema';

service ClaimService {
  entity Claims     as projection on db.Claims;
  entity ClaimItems as projection on db.ClaimItems;
  @readonly entity Employees  as projection on db.Employees;
  @readonly entity Categories as projection on db.Categories;
}
```

## 0.4 Labels and Fiori screens: `srv/annotations.cds`

This gives us a ready list page and object page in the Fiori preview. We don't build screens today.

```cds
using { ClaimService } from './claim-service';

annotate ClaimService.Claims with {
  claimNo     @title: 'Claim No';
  title       @title: 'Title';
  employee    @title: 'Employee';
  status      @title: 'Status';
  submittedAt @title: 'Submitted At';
  total       @title: 'Total (INR)';
};

annotate ClaimService.ClaimItems with {
  expenseDate @title: 'Date';
  category    @title: 'Category';
  description @title: 'Description';
  amount      @title: 'Amount (INR)';
};

annotate ClaimService.Claims with @(
  UI.HeaderInfo: {
    TypeName      : 'Claim',
    TypeNamePlural: 'Claims',
    Title         : { Value: title },
    Description   : { Value: claimNo }
  },
  UI.SelectionFields: [ status, employee_ID ],
  UI.LineItem: [
    { Value: claimNo },
    { Value: title },
    { Value: employee.name, Label: 'Employee' },
    { Value: status },
    { Value: total },
    { Value: submittedAt }
  ],
  UI.FieldGroup #Main: { Data: [
    { Value: title },
    { Value: employee_ID },
    { Value: status },
    { Value: total },
    { Value: submittedAt }
  ]},
  UI.Facets: [
    { $Type: 'UI.ReferenceFacet', Label: 'General', Target: '@UI.FieldGroup#Main' },
    { $Type: 'UI.ReferenceFacet', Label: 'Items',   Target: 'items/@UI.LineItem' }
  ]
);

annotate ClaimService.ClaimItems with @(
  UI.LineItem: [
    { Value: expenseDate },
    { Value: category_code, Label: 'Category' },
    { Value: description },
    { Value: amount }
  ]
);
```

## 0.5 Sample data (folder `db/data`)

File names follow the rule `<namespace>-<Entity>.csv`.

**`db/data/expenses-Employees.csv`**
```csv
ID;name;email;department;manager_ID
E001;Arjun Mehta;arjun.mehta@example.com;Sales;
E002;Priya Sharma;priya.sharma@example.com;Sales;E001
E003;Rahul Verma;rahul.verma@example.com;Sales;E001
E004;Neha Iyer;neha.iyer@example.com;Finance;
E005;Kavya Nair;kavya.nair@example.com;Finance;E004
```

**`db/data/expenses-Categories.csv`** (limit = highest amount for one item, in INR)
```csv
code;name;limit
TAXI;Taxi;3000
MEALS;Meals;2000
HOTEL;Hotel;8000
FLIGHT;Flight;25000
OFFICE;Office supplies;5000
```

**`db/data/expenses-Claims.csv`**
```csv
ID;claimNo;title;employee_ID;status;submittedAt;total
c1000000-0000-4000-8000-000000000001;CLM-2026-001;Client visit Mumbai;E002;A;2026-11-20T10:00:00Z;17500
c1000000-0000-4000-8000-000000000002;CLM-2026-002;Pune trade fair;E003;S;2026-12-05T09:30:00Z;2450
c1000000-0000-4000-8000-000000000003;CLM-2026-003;Team lunch;E001;R;2026-12-08T14:15:00Z;4800
c1000000-0000-4000-8000-000000000004;CLM-2026-004;Office printer ink;E005;S;2026-12-10T11:00:00Z;3400
c1000000-0000-4000-8000-000000000005;CLM-2026-005;Client visit Chennai;E002;N;;27050
c1000000-0000-4000-8000-000000000006;CLM-2026-006;Bangalore workshop;E003;N;;950
```

**`db/data/expenses-ClaimItems.csv`**
```csv
ID;claim_ID;expenseDate;category_code;description;amount
d1000000-0000-4000-8000-000000000001;c1000000-0000-4000-8000-000000000001;2026-11-17;FLIGHT;Delhi to Mumbai return;9800
d1000000-0000-4000-8000-000000000002;c1000000-0000-4000-8000-000000000001;2026-11-17;HOTEL;Hotel, 1 night;6500
d1000000-0000-4000-8000-000000000003;c1000000-0000-4000-8000-000000000001;2026-11-18;TAXI;Airport to client;1200
d1000000-0000-4000-8000-000000000004;c1000000-0000-4000-8000-000000000002;2026-12-02;TAXI;Office to fair, return;1800
d1000000-0000-4000-8000-000000000005;c1000000-0000-4000-8000-000000000002;2026-12-02;MEALS;Lunch at the fair;650
d1000000-0000-4000-8000-000000000006;c1000000-0000-4000-8000-000000000003;2026-12-06;MEALS;Team lunch, 6 people;4800
d1000000-0000-4000-8000-000000000007;c1000000-0000-4000-8000-000000000004;2026-12-09;OFFICE;Printer ink, 4 cartridges;3400
d1000000-0000-4000-8000-000000000008;c1000000-0000-4000-8000-000000000005;2026-12-14;FLIGHT;Delhi to Chennai return;11200
d1000000-0000-4000-8000-000000000009;c1000000-0000-4000-8000-000000000005;2026-12-14;HOTEL;Hotel, 2 nights;14000
d1000000-0000-4000-8000-000000000010;c1000000-0000-4000-8000-000000000005;2026-12-15;MEALS;Dinner with client;1850
d1000000-0000-4000-8000-000000000011;c1000000-0000-4000-8000-000000000006;2026-12-16;TAXI;Home to airport;950
```

> The IDs look long because they are UUIDs (a unique ID made of letters and numbers). We wrote simple ones so you can see which item belongs to which claim.

## 0.6 The test file: `test.http` (in the project root)

Requests 3 to 6 break a company rule. We use them in Topic 1.

```http
@server = http://localhost:4004
@svc = {{server}}/odata/v4/claim

## 1. Read all claims with their items
GET {{svc}}/Claims?$expand=items

## 2. A good claim: this one SHOULD be saved
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Hyderabad client visit",
  "employee_ID": "E002",
  "items": [
    { "expenseDate": "2026-12-12", "category_code": "TAXI", "description": "Airport to client", "amount": 1400 }
  ]
}

## 3. BAD: amount is 0
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Zero taxi",
  "employee_ID": "E003",
  "items": [
    { "expenseDate": "2026-12-12", "category_code": "TAXI", "description": "Taxi", "amount": 0 }
  ]
}

## 4. BAD: the date is in the future
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Future hotel",
  "employee_ID": "E003",
  "items": [
    { "expenseDate": "2030-01-15", "category_code": "HOTEL", "description": "Hotel, 1 night", "amount": 5000 }
  ]
}

## 5. BAD: dinner of 3,500 is over the Meals limit of 2,000
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Big dinner",
  "employee_ID": "E002",
  "items": [
    { "expenseDate": "2026-12-12", "category_code": "MEALS", "description": "Dinner", "amount": 3500 }
  ]
}

## 6. BAD: submitted with no items
POST {{svc}}/Claims
Content-Type: application/json

{
  "title": "Empty claim",
  "employee_ID": "E002",
  "status": "S"
}
```

## 0.7 Install

```bash
npm install
```

## 0.8 Run

```bash
cds watch
```

You should see:

```
  > init from db/data/expenses-Employees.csv
  > init from db/data/expenses-Claims.csv
  > init from db/data/expenses-ClaimItems.csv
  > init from db/data/expenses-Categories.csv
[cds] - serving ClaimService { at: [ '/odata/v4/claim' ] }
[cds] - server listening on { url: 'http://localhost:4004' }
```

> A line "ExperimentalWarning: SQLite is an experimental feature" may appear. It's harmless.

## 0.9 Check it works

1. Open `http://localhost:4004`. Click **Claims**: you see 6 claims.
2. Next to Claims, click **Fiori preview**: a list page with Claim No, Title, Employee, Status, Total.
3. Open `test.http` and click **Send Request** above request 1: `200 OK` with claims and their items.

| Claim | Employee | Status | Total (INR) |
| --- | --- | --- | --- |
| CLM-2026-001 Client visit Mumbai | Priya | Approved | 17,500 |
| CLM-2026-002 Pune trade fair | Rahul | Submitted | 2,450 |
| CLM-2026-003 Team lunch | Arjun | Rejected | 4,800 |
| CLM-2026-004 Office printer ink | Kavya | Submitted | 3,400 |
| CLM-2026-005 Client visit Chennai | Priya | New | 27,050 |
| CLM-2026-006 Bangalore workshop | Rahul | New | 950 |

**Common mistakes**
- Running `cds init expense-claims` without `--nodejs`: you get no `package.json`, and `npm install` fails.
- A CSV file name that doesn't match `expenses-<Entity>.csv`: no "init from" line, and the table is empty.
- Running `cds watch` in the parent folder instead of inside `expense-claims`.

---

[All topics](README.md) · [Next: Topic 1: The pain, and what annotations can fix →](01-the-pain-and-assert.md)
