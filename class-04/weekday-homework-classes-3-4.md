# Classes 3 and 4: Weekday homework (Monday to Friday)

You asked for more step-by-step practice during the week. Here it is: one new project, built a little more each day. About 45 minutes a day.

The project is **leave requests**: employees ask for days off, and HR approves or rejects them. It's new, so you can't copy from class. But every day uses something from Class 3 or Class 4, and each day says which part.

**How to use it**

- Do one day at a time, in order. Each day starts from the project as you left it the day before.
- Type the code yourself instead of copying, at least the first time. Typing is how it sticks.
- Every day ends with **Check yourself** questions. Answers are at the end of the file.
- Post the day's screenshot in the WhatsApp group. Stuck? Post the error message and the day and step number.
- Thursday and Friday need internet: the Fiori app loads SAPUI5 from SAP's site.

| Day | What you build | Topic you practise |
| --- | --- | --- |
| Monday | Employees, leave types and requests, sample data, `$metadata` | Class 3 Part A |
| Tuesday | OData questions, then a read-only report service for HR | Class 3 Concepts 1 to 3 |
| Wednesday | Days per employee, per type, per status: views with totals | Class 3 Concepts 4 and 5 |
| Thursday | Generate the Fiori app, then columns, filters, object page, labels | Class 4 Parts B and C, Concepts 1 to 5 |
| Friday | Colours, dropdowns, draft, and your own rules on Save | Class 4 Concepts 6 to 8, Bonus 9 |

**Stuck on a day?** `leave-requests-solution.zip` in the group is the finished project (Friday). Compare your files with it.

---

## Monday: A fresh project (about 45 minutes)

**Goal:** a new project with three linked entities and data. **Practise:** Class 3 Part A.

### Step 1: Create the project

Open your course folder in VS Code (not the helpdesk project). In a terminal:

```bash
cds init leave-requests --nodejs
cd leave-requests
code -r .
```

In the new window, open a terminal and run:

```bash
npm install
cds watch
```

**Expected:** `No models found`. Keep `cds watch` running. The prompt must end with `leave-requests>`.

### Step 2: The data model

Create `db/common.cds`:

```cds
namespace leave;

// Where a leave request is in its life
type LeaveStatus : String(10) enum {
  Pending;
  Approved;
  Rejected;
}
```

Create `db/schema.cds`:

```cds
namespace leave;

using { cuid, managed } from '@sap/cds/common';
using { leave.LeaveStatus } from './common';

// A person who works here
entity Employees : cuid {
  name       : String(100) @mandatory;
  department : String(50);
  requests   : Association to many LeaveRequests on requests.employee = $self;
}

// A kind of leave, like Annual or Sick
entity LeaveTypes {
  key code        : String(10);
      name        : String(50);
      daysPerYear : Integer;
}

// One request for days off
entity LeaveRequests : cuid, managed {
  @assert.target
  employee  : Association to Employees;
  @assert.target
  type      : Association to LeaveTypes;
  startDate : Date @mandatory;
  endDate   : Date @mandatory;
  @assert.range: [1, 30]
  days      : Integer;
  reason    : String(500);
  @assert.range
  status    : LeaveStatus default 'Pending';
  notes     : Composition of many Notes on notes.request = $self;
}

// A note from the manager or HR on a request
entity Notes : cuid, managed {
  request : Association to LeaveRequests;
  text    : String(500);
  author  : String(100);
}
```

| Code | Meaning |
| --- | --- |
| `entity Employees : cuid` | An employee gets a UUID key `ID` for free |
| `requests : Association to many LeaveRequests on requests.employee = $self` | From an employee to all their requests. No column: it's the way back |
| `key code : String(10)` in `LeaveTypes` | Our own key, like `Categories` in the helpdesk: `ANNUAL`, `SICK`, `CASUAL` |
| `LeaveRequests : cuid, managed` | A request gets `ID`, `createdAt`, `createdBy`, `modifiedAt`, `modifiedBy` |
| `@assert.target` | Refuse an employee or a leave type that doesn't exist |
| `startDate : Date @mandatory` | A date with no time. A request needs both dates |
| `@assert.range: [1, 30]` on `days` | Between 1 and 30 days |
| `@assert.range` on `status` | Only Pending, Approved or Rejected |
| `notes : Composition of many Notes` | Notes are **part of** the request, like comments in the helpdesk |

### Step 3: The service

Create `srv/leave-service.cds`:

```cds
using leave from '../db/schema';

service LeaveService {
  entity LeaveRequests as projection on leave.LeaveRequests;
  entity Notes         as projection on leave.Notes;
  entity Employees     as projection on leave.Employees;
  @readonly entity LeaveTypes as projection on leave.LeaveTypes;
}
```

**Expected:** the terminal says `serving LeaveService` at `/odata/v4/leave`.

### Step 4: Sample data

Create the folder `db/data` and these four files. The names must be `leave-` + entity name + `.csv`.

`db/data/leave-Employees.csv`:

```csv
ID,name,department
a0000000-0000-4000-8000-000000000001,Priya Sharma,Finance
a0000000-0000-4000-8000-000000000002,Arjun Mehta,IT
a0000000-0000-4000-8000-000000000003,Lakshmi Iyer,HR
a0000000-0000-4000-8000-000000000004,Rahul Verma,Sales
a0000000-0000-4000-8000-000000000005,Sneha Reddy,IT
a0000000-0000-4000-8000-000000000006,Kiran Das,Sales
```

`db/data/leave-LeaveTypes.csv`:

```csv
code,name,daysPerYear
ANNUAL,Annual leave,20
SICK,Sick leave,10
CASUAL,Casual leave,6
```

`db/data/leave-LeaveRequests.csv`:

```csv
ID,employee_ID,type_code,startDate,endDate,days,reason,status
b0000000-0000-4000-8000-000000000001,a0000000-0000-4000-8000-000000000001,ANNUAL,2026-12-22,2026-12-31,8,Year-end trip,Approved
b0000000-0000-4000-8000-000000000002,a0000000-0000-4000-8000-000000000002,SICK,2026-11-03,2026-11-04,2,Fever,Approved
b0000000-0000-4000-8000-000000000003,a0000000-0000-4000-8000-000000000003,CASUAL,2026-12-15,2026-12-15,1,Bank work,Pending
b0000000-0000-4000-8000-000000000004,a0000000-0000-4000-8000-000000000004,ANNUAL,2027-01-05,2027-01-16,10,Family wedding,Pending
b0000000-0000-4000-8000-000000000005,a0000000-0000-4000-8000-000000000005,ANNUAL,2026-10-12,2026-10-16,5,Diwali at home,Approved
b0000000-0000-4000-8000-000000000006,a0000000-0000-4000-8000-000000000006,SICK,2026-11-20,2026-11-20,1,Headache,Rejected
b0000000-0000-4000-8000-000000000007,a0000000-0000-4000-8000-000000000001,CASUAL,2026-11-14,2026-11-14,1,Moving house,Approved
b0000000-0000-4000-8000-000000000008,a0000000-0000-4000-8000-000000000002,ANNUAL,2027-02-02,2027-02-06,5,Trek in the hills,Pending
b0000000-0000-4000-8000-000000000009,a0000000-0000-4000-8000-000000000004,SICK,2026-12-01,2026-12-03,3,Flu,Approved
b0000000-0000-4000-8000-000000000010,a0000000-0000-4000-8000-000000000005,CASUAL,2026-12-18,2026-12-19,2,Concert,Rejected
b0000000-0000-4000-8000-000000000011,a0000000-0000-4000-8000-000000000003,ANNUAL,2026-09-07,2026-09-10,4,Vacation,Approved
b0000000-0000-4000-8000-000000000012,a0000000-0000-4000-8000-000000000002,CASUAL,2026-12-24,2026-12-24,1,Christmas Eve,Pending
```

`db/data/leave-Notes.csv`:

```csv
ID,request_ID,text,author
c0000000-0000-4000-8000-000000000001,b0000000-0000-4000-8000-000000000006,Please attach a doctor's note next time.,Lakshmi Iyer
c0000000-0000-4000-8000-000000000002,b0000000-0000-4000-8000-000000000004,Waiting for the sales manager's approval.,Lakshmi Iyer
c0000000-0000-4000-8000-000000000003,b0000000-0000-4000-8000-000000000004,Kiran will cover Rahul's accounts that week.,Kiran Das
```

**Expected:** four `init from db/data/...` lines. `LeaveRequests` has 12 requests.

What's in the data: 6 employees, 3 leave types, 12 requests (6 Approved, 4 Pending, 2 Rejected), 3 notes. **Family wedding** (Rahul) has 2 notes. Remember it for Thursday.

### Step 5: test.http and `$metadata`

Create `test.http` in the project root:

```http
@server = http://localhost:4004
@leave = {{server}}/odata/v4/leave

### M1. All employees, with a count
GET {{leave}}/Employees?$count=true

### M2. One request with its employee and its notes
GET {{leave}}/LeaveRequests(b0000000-0000-4000-8000-000000000004)?$expand=employee,notes

### M3. A request with a leave type that does not exist
POST {{leave}}/LeaveRequests
Content-Type: application/json

{ "employee_ID": "a0000000-0000-4000-8000-000000000006", "type_code": "PAID", "startDate": "2027-03-08", "endDate": "2027-03-10", "days": 3 }

### M4. $metadata
GET {{leave}}/$metadata
```

**Expected:**

| Request | What you see |
| --- | --- |
| M1 | `"@odata.count": 6` and 6 employees |
| M2 | Family wedding, 10 days, Rahul Verma, 2 notes |
| M3 | 400, `Target with this key doesn't exist.` There is no leave type `PAID`. That's `@assert.target` |
| M4 | The XML description. Search for `LeaveRequests/status`: you find `Validation.AllowedValues` |

**Common errors**

| What you see | Fix |
| --- | --- |
| A CSV has no `init from` line | The file name is wrong. It must start with `leave-` |
| `ERR_UNSUPPORTED_ESM_URL_SCHEME` | You're in the parent folder. `cd leave-requests` |

### Check yourself (Monday)

1. Which columns does the table `leave_LeaveRequests` have for `employee` and `type`? Why those names?
2. In M3, change `PAID` to `ANNUAL` and `days` to `45`. What happens, and which line in the schema decides?
3. Why are notes a composition, but the employee an association?

---

## Tuesday: OData questions and a report service (about 45 minutes)

**Goal:** answer HR's questions with the address alone, then a read-only service for the HR manager. **Practise:** Class 3 Concepts 1 to 3.

### Step 1: Questions with the address

Add to `test.http`:

```http
### T1. Pending requests, earliest first, with the employee's name
GET {{leave}}/LeaveRequests?$filter=status eq 'Pending'&$select=startDate,days&$expand=employee($select=name)&$orderby=startDate

### T2. Requests of 5 days or more, longest first
GET {{leave}}/LeaveRequests?$filter=days ge 5&$select=reason,days&$orderby=days desc

### T3. How many sick leave requests?
GET {{leave}}/LeaveRequests?$filter=type_code eq 'SICK'&$count=true&$select=days

### T4. Requests of people in IT (a filter through a link)
GET {{leave}}/LeaveRequests?$filter=employee/department eq 'IT'&$select=reason,status&$expand=employee($select=name)

### T5. Requests that start in December 2026
GET {{leave}}/LeaveRequests?$filter=startDate ge 2026-12-01 and startDate le 2026-12-31&$select=startDate,reason&$orderby=startDate
```

**Expected:** T1 gives 4 requests, the first is Lakshmi Iyer on 2026-12-15. T2 gives 4: Family wedding (10) first. T3 gives a count of 3. T4 gives 5. T5 gives 5, from Flu (Dec 1) to Christmas Eve (Dec 24).

Dates in `$filter` have no quotes: `2026-12-01`, not `'2026-12-01'`.

### Step 2: A read-only service for HR

The HR manager wants the names, not IDs, and must not change anything. Create `srv/hr-report-service.cds`:

```cds
using leave from '../db/schema';

// Read-only reports for the HR manager
service HRReportService {

  // Requests with the employee and type names flat, no "who changed it" fields
  @readonly
  entity Requests as projection on leave.LeaveRequests {
    ID,
    employee.name       as employeeName,
    employee.department as department,
    type.name           as leaveType,
    startDate,
    endDate,
    days,
    status
  };

  // Only the requests that still wait for a decision
  @readonly
  entity PendingRequests as projection on leave.LeaveRequests {
    ID,
    employee.name as employeeName,
    type.name     as leaveType,
    startDate,
    days
  } where status = 'Pending';
}
```

| Code | Meaning |
| --- | --- |
| `service HRReportService` | A second door into the same data. CAP serves it at `/odata/v4/hrreport` (lower case, no dash, no `Service`) |
| `@readonly` on each entity | No create, change or delete through this door |
| `employee.name as employeeName` | A **path expression**: follow the association and bring the name in as a flat field |
| `{ ID, ... }` | Only these fields. `createdBy` and the rest are left out |
| `where status = 'Pending'` | This entity only ever shows pending requests |

Add to `test.http`:

```http
@hr = {{server}}/odata/v4/hrreport

### T6. Pending requests for HR, flat
GET {{hr}}/PendingRequests?$orderby=startDate

### T7. HR tries to delete a request
DELETE {{hr}}/Requests(b0000000-0000-4000-8000-000000000001)
```

**Expected:** T6 gives 4 rows like `{ "employeeName": "Lakshmi Iyer", "leaveType": "Casual leave", "startDate": "2026-12-15", "days": 1 }`. T7 gives 405, `Entity "HRReportService.Requests" is read-only`.

**Common errors**

| What you see | Fix |
| --- | --- |
| 404 on `/odata/v4/hr-report` | The address is `/odata/v4/hrreport`. Check the `serving` line in the terminal |
| T7 deletes the request | `@readonly` was written above `service`, not above each `entity`. On the service it isn't enough (tested). Put it on each entity |
| `Duplicate definition` | `Requests` is defined twice. Every entity name in a service must be unique |

### Check yourself (Tuesday)

1. In T1, what's the difference between `$select=startDate,days` and `$filter=status eq 'Pending'`?
2. Why doesn't `HRReportService.Requests` show `createdBy`?
3. Kiran Das asks for leave. Which address shows only Kiran's requests, using the name, not the ID?

---

## Wednesday: Totals with views (about 45 minutes)

**Goal:** HR asks *"How many days has each person taken? How much of each leave type is used? How many requests are still pending?"* **Practise:** Class 3 Concepts 4 and 5.

### Step 1: Four views

Open `srv/hr-report-service.cds`. Add these four entities **inside** the service, just before the last `}`:

```cds
  // Approved days per employee
  @readonly
  entity DaysByEmployee as select from leave.LeaveRequests {
    key employee.ID   as employeeID,
        employee.name as employeeName : String(100),
        count(ID)     as requests     : Integer,
        sum(days)     as days         : Integer
  } where status = 'Approved'
    group by employee.ID, employee.name;

  // Approved days per leave type, next to the yearly allowance
  @readonly
  entity DaysByType as select from leave.LeaveRequests {
    key type.code        as type        : String(10),
        type.name        as leaveType   : String(50),
        type.daysPerYear as daysPerYear : Integer,
        sum(days)        as daysTaken   : Integer
  } where status = 'Approved'
    group by type.code, type.name, type.daysPerYear;

  // How many requests in each status
  @readonly
  entity RequestsByStatus as select from leave.LeaveRequests {
    key status,
        count(ID) as requests : Integer
  } group by status;

  // The 2 employees with the most approved days
  @readonly
  entity TopTakers as select from DaysByEmployee {
    key employeeID,
        employeeName,
        days
  } order by days desc
    limit 2;
```

| Code | Meaning |
| --- | --- |
| `as select from leave.LeaveRequests { ... }` | A **view**: a saved question. CAP makes it a SQL view |
| `key employee.ID as employeeID` | A view needs a key. One row per employee, so the employee's ID |
| `count(ID)`, `sum(days)` | Count the requests, add up the days |
| `: Integer` | The type of a calculated field. Without it, OData doesn't know it |
| `where status = 'Approved'` | Only approved days count as taken |
| `group by employee.ID, employee.name` | One row per employee. Every field that isn't counted or summed must be here |
| `select from DaysByEmployee` | A view on a view |
| `order by days desc limit 2` | The top 2 |

Add to `test.http`:

```http
### W1. Approved days per employee, most first
GET {{hr}}/DaysByEmployee?$orderby=days desc

### W2. Days taken per leave type
GET {{hr}}/DaysByType

### W3. Requests per status
GET {{hr}}/RequestsByStatus

### W4. The top 2
GET {{hr}}/TopTakers

### W5. Leave types with more than 5 days taken
GET {{hr}}/DaysByType?$filter=daysTaken gt 5
```

**Expected** (tested with cds 10.2.2):

| Request | Result |
| --- | --- |
| W1 | 5 rows: Priya Sharma 9 days (2 requests), Sneha Reddy 5, Lakshmi Iyer 4, Rahul Verma 3, Arjun Mehta 2 |
| W2 | Annual leave 17 of 20, Casual leave 1 of 6, Sick leave 5 of 10 |
| W3 | Approved 6, Pending 4, Rejected 2 |
| W4 | Priya Sharma 9, Sneha Reddy 5 |
| W5 | Only Annual leave (17) |

**Common errors**

| What you see | Fix |
| --- | --- |
| `... is not in the GROUP BY` or a compile error about it | A field is selected but not grouped. Add it to `group by` |
| A view has no key | Add `key` to the field that makes each row unique |
| W1 has 6 rows | `where status = 'Approved'` is missing: Kiran's rejected request counts |

### Check yourself (Wednesday)

1. Why is Kiran Das missing from W1?
2. Why must `type.daysPerYear` be in the `group by` of `DaysByType`?
3. Write a view `DaysByDepartment`: approved days per department. What does IT have?

---

## Thursday: The Fiori app (about 45 minutes)

**Goal:** a screen for HR: a list of requests, filters, and a page for each request. **Practise:** Class 4 Parts B and C, Concepts 1 to 5.

### Step 1: Generate the app

Stop `cds watch` (Ctrl+C). Press **Ctrl+Shift+P**, choose **Fiori: Open Application Generator**:

1. **Template:** List Report Page.
2. **Data source:** Use a Local CAP Project. CAP project: **leave-requests**. OData service: **LeaveService (Node.js)**.
3. **Main entity:** LeaveRequests. Navigation entity: None. Automatically add table columns: Yes. Table type: Responsive.
4. **Module name:** `requests`. **Application title:** `Leave Requests`. Everything else: default or No.
5. **Finish**. Wait until the terminal is quiet.

Run `npm run watch-requests`, or `cds watch` and open `/requests/index.html`. Press **Go**.

**Expected:** 12 requests with technical headers: `employee_ID`, `type_code`, `startDate`... The Employee column is a long ID.

### Step 2: Empty the file, then build it yourself

Open `app/requests/annotations.cds`, delete everything, save. Refresh: no columns. The data is still there (`/odata/v4/leave/LeaveRequests`).

Now replace the whole file with:

```cds
using LeaveService as service from '../../srv/leave-service';

annotate service.LeaveRequests with @(

  // Filters in the filter bar
  UI.SelectionFields: [ status, type_code, employee_ID ],

  // Columns of the list page
  UI.LineItem: [
    { Value: employee.name, Label: 'Employee' },
    { Value: type_code },
    { Value: startDate },
    { Value: endDate },
    { Value: days },
    { Value: status }
  ],

  // Header of the object page
  UI.HeaderInfo: {
    TypeName      : 'Leave request',
    TypeNamePlural: 'Leave requests',
    Title         : { Value: reason },
    Description   : { Value: status }
  },

  // Fields of the Request section
  UI.FieldGroup #Request: { Data: [
    { Value: employee_ID },
    { Value: type_code },
    { Value: reason }
  ]},

  // Fields of the Dates section
  UI.FieldGroup #Dates: { Data: [
    { Value: startDate },
    { Value: endDate },
    { Value: days },
    { Value: status }
  ]},

  // Sections of the object page: two forms and a table
  UI.Facets: [
    { $Type: 'UI.ReferenceFacet', ID: 'Request', Label: 'Request', Target: '@UI.FieldGroup#Request' },
    { $Type: 'UI.ReferenceFacet', ID: 'Dates',   Label: 'Dates',   Target: '@UI.FieldGroup#Dates' },
    { $Type: 'UI.ReferenceFacet', ID: 'Notes',   Label: 'Notes',   Target: 'notes/@UI.LineItem' }
  ]
);

// Columns of the notes table on the object page
annotate service.Notes with @(UI.LineItem: [
  { Value: text },
  { Value: author },
  { Value: createdAt, Label: 'Written on' }
]);
```

| Code | Meaning |
| --- | --- |
| `UI.SelectionFields` | Three filters: status, leave type, employee |
| `{ Value: employee.name, Label: 'Employee' }` | The employee's name through the association, not the ID |
| `UI.HeaderInfo` | The page title is the reason, the status under it |
| `UI.FieldGroup #Request` and `#Dates` | Two forms with their own qualifiers |
| `UI.Facets` | Three sections: the two forms and the notes table |
| `Target: 'notes/@UI.LineItem'` | Follow the composition `notes` and use the Notes columns |
| `annotate service.Notes with @(UI.LineItem: ...)` | The columns of the notes table |

### Step 3: Labels in the schema

Replace the whole `db/schema.cds` with:

```cds
namespace leave;

using { cuid, managed } from '@sap/cds/common';
using { leave.LeaveStatus } from './common';

// A person who works here
entity Employees : cuid {
  name       : String(100) @title: 'Employee' @mandatory;
  department : String(50)  @title: 'Department';
  requests   : Association to many LeaveRequests on requests.employee = $self;
}

// A kind of leave, like Annual or Sick
entity LeaveTypes {
  key code        : String(10) @title: 'Leave type';
      name        : String(50) @title: 'Leave type';
      daysPerYear : Integer    @title: 'Days per year';
}

// One request for days off
entity LeaveRequests : cuid, managed {
  @assert.target
  employee  : Association to Employees @title: 'Employee';
  @assert.target
  type      : Association to LeaveTypes @title: 'Leave type';
  startDate : Date @title: 'From' @mandatory;
  endDate   : Date @title: 'To' @mandatory;
  @assert.range: [1, 30]
  days      : Integer @title: 'Days';
  reason    : String(500) @title: 'Reason';
  @assert.range
  status    : LeaveStatus @title: 'Status' default 'Pending';
  notes     : Composition of many Notes on notes.request = $self;
}

// A note from the manager or HR on a request
entity Notes : cuid, managed {
  request : Association to LeaveRequests;
  text    : String(500) @title: 'Note';
  author  : String(100) @title: 'Written by';
}
```

Each field got a `@title`. We write it in `schema.cds`, so every screen and every app on this data uses it.

Save. Refresh.

**Expected:**

- Columns: **Employee**, **Leave type**, **From**, **To**, **Days**, **Status**. Dates show as `Dec 22, 2026`.
- Filters: **Status**, **Leave type**, **Employee**.
- Click Rahul Verma's **Family wedding**: title **Family wedding**, **Pending** under it, three sections, **Notes (2)**.
- The **Employee** field shows a long ID, and **Leave type** shows `ANNUAL`. That's Friday.

**Common errors**

| What you see | Fix |
| --- | --- |
| "A module with this name already exists" | Delete `app/requests`, or pick another module name |
| Nothing shows, and no error | A lowercase annotation name, like `value:` or `lineItem`. They are case-sensitive |
| A section is missing | The qualifier in `Target` differs: `#Dates` in both places |
| A header still shows `startDate` | A `Label` in the generated file wins over `@title`. You emptied the file? Check again |

### Check yourself (Thursday)

1. Which file makes CAP load `app/requests/annotations.cds`?
2. Why did we use `employee.name` in the list, but `employee_ID` in the form?
3. Rename `#Dates` to `#Date` only in the field group. What happens to the page?

---

## Friday: Colours, dropdowns, draft and your own rules (about 45 minutes)

**Goal:** HR approves and creates requests in the app, picks names from lists, and the app stops wrong data. **Practise:** Class 4 Concepts 6 to 8, Bonus 9.

### Step 1: The colour number

Replace the whole `db/schema.cds` with:

```cds
namespace leave;

using { cuid, managed } from '@sap/cds/common';
using { leave.LeaveStatus } from './common';

// A person who works here
entity Employees : cuid {
  name       : String(100) @title: 'Employee' @mandatory;
  department : String(50)  @title: 'Department';
  requests   : Association to many LeaveRequests on requests.employee = $self;
}

// A kind of leave, like Annual or Sick
entity LeaveTypes {
  key code        : String(10) @title: 'Leave type';
      name        : String(50) @title: 'Leave type';
      daysPerYear : Integer    @title: 'Days per year';
}

// One request for days off
entity LeaveRequests : cuid, managed {
  @assert.target
  employee  : Association to Employees @title: 'Employee';
  @assert.target
  type      : Association to LeaveTypes @title: 'Leave type';
  startDate : Date @title: 'From' @mandatory;
  endDate   : Date @title: 'To' @mandatory;
  @assert.range: [1, 30]
  days      : Integer @title: 'Days';
  reason    : String(500) @title: 'Reason';
  @assert.range
  status    : LeaveStatus @title: 'Status' default 'Pending';
  notes     : Composition of many Notes on notes.request = $self;

  // Colours for the Fiori app: 1 = red, 2 = orange, 3 = green
  statusCriticality : Integer = (status = 'Rejected' ? 1 : (status = 'Pending' ? 2 : 3));
}

// A note from the manager or HR on a request
entity Notes : cuid, managed {
  request : Association to LeaveRequests;
  text    : String(500) @title: 'Note';
  author  : String(100) @title: 'Written by';
}
```

Only the `statusCriticality` lines are new: Rejected red, Pending orange, Approved green.

### Step 2: Colours, value help and draft

Replace the whole `app/requests/annotations.cds` with:

```cds
using LeaveService as service from '../../srv/leave-service';

// Draft: Create, Edit, Save and Discard
annotate service.LeaveRequests with @odata.draft.enabled;

annotate service.LeaveRequests with @(

  // Filters in the filter bar
  UI.SelectionFields: [ status, type_code, employee_ID ],

  // Columns of the list page
  UI.LineItem: [
    { Value: employee.name, Label: 'Employee' },
    { Value: type_code },
    { Value: startDate },
    { Value: endDate },
    { Value: days },
    { Value: status, Criticality: statusCriticality }
  ],

  // Header of the object page
  UI.HeaderInfo: {
    TypeName      : 'Leave request',
    TypeNamePlural: 'Leave requests',
    Title         : { Value: reason },
    Description   : { Value: status }
  },

  // Fields of the Request section
  UI.FieldGroup #Request: { Data: [
    { Value: reason },
    { Value: employee_ID },
    { Value: type_code }
  ]},

  // Fields of the Dates section
  UI.FieldGroup #Dates: { Data: [
    { Value: startDate },
    { Value: endDate },
    { Value: days },
    { Value: status, Criticality: statusCriticality }
  ]},

  // Sections of the object page: two forms and a table
  UI.Facets: [
    { $Type: 'UI.ReferenceFacet', ID: 'Request', Label: 'Request', Target: '@UI.FieldGroup#Request' },
    { $Type: 'UI.ReferenceFacet', ID: 'Dates',   Label: 'Dates',   Target: '@UI.FieldGroup#Dates' },
    { $Type: 'UI.ReferenceFacet', ID: 'Notes',   Label: 'Notes',   Target: 'notes/@UI.LineItem' }
  ]
);

// Columns of the notes table on the object page
annotate service.Notes with @(UI.LineItem: [
  { Value: text },
  { Value: author },
  { Value: createdAt, Label: 'Written on' }
]);

// Names instead of codes and IDs, and lists to pick from
annotate service.LeaveRequests with {

  // Leave type: show the name, pick it from a dropdown
  type @Common: {
    Text                    : type.name,
    TextArrangement         : #TextOnly,
    ValueListWithFixedValues: true,
    ValueList: {
      CollectionPath: 'LeaveTypes',
      Parameters    : [
        { $Type: 'Common.ValueListParameterInOut',       LocalDataProperty: type_code, ValueListProperty: 'code' },
        { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'name' }
      ]
    }
  };

  // Employee: show the name, pick it in a search dialog
  employee @Common: {
    Text           : employee.name,
    TextArrangement: #TextOnly,
    ValueList: {
      CollectionPath: 'Employees',
      Parameters    : [
        { $Type: 'Common.ValueListParameterInOut',       LocalDataProperty: employee_ID, ValueListProperty: 'ID' },
        { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'name' },
        { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'department' }
      ]
    }
  };

  reason @UI.MultiLineText;
};

// Hide the technical ID of an employee in the search dialog
annotate service.Employees with {
  ID @UI.Hidden;
};
```

| Code | Meaning |
| --- | --- |
| `annotate service.LeaveRequests with @odata.draft.enabled;` | Create, Edit, Save and Discard. Notes come along: they are a composition |
| `Criticality: statusCriticality` | The colour, in the list and the form |
| `{ Value: reason }` first in `#Request` | The box where a new request gets its reason |
| `type @Common: { Text..., ValueListWithFixedValues... }` | Leave type shows its name and is a **dropdown** (3 values) |
| `employee @Common: { ... }` without fixed values | Employee shows the name and is a **search dialog**: a company has hundreds of people |
| `ID @UI.Hidden` | Don't show the employee's UUID in the dialog |
| `reason @UI.MultiLineText` | A big text box for the reason |

### Step 3: Your own rules on Save

Create `srv/leave-service.js`:

```js
import cds from '@sap/cds'

export default class LeaveService extends cds.ApplicationService {
  init() {

    // Runs when a leave request draft is saved
    this.before('SAVE', 'LeaveRequests', req => {
      const { startDate, endDate, status, notes } = req.data

      // Rule 1: the last day can't be before the first day
      if (startDate && endDate && endDate < startDate) {
        req.error({ status: 400, message: 'The last day is before the first day', target: 'endDate' })
      }

      // Rule 2: a rejected request needs a note that says why
      if (status === 'Rejected' && !notes?.length) {
        req.error({ status: 400, message: 'Add a note that says why the request is rejected', target: 'notes' })
      }
    })

    return super.init()
  }
}
```

Rule 1: `endDate < startDate` compares two dates as text (`2027-03-08` < `2027-03-10`). That works because the format is year-month-day.

Save everything. The terminal shows `impl: 'srv/leave-service.js'`. Refresh the app.

### Step 4: The proof

1. **Colours:** Approved green, Pending orange, Rejected red.
2. **Dropdowns:** the Leave type filter is a dropdown with 3 names. The Employee filter opens a dialog with name and department.
3. **Create:** press **Create**. Reason `Holiday`, Employee `Kiran Das`, Leave type `Annual leave`, From `Mar 10, 2027`, To `Mar 8, 2027`, Days `3`. Press **Create**.
   **Expected:** **The last day is before the first day**, and the To box turns red. Fix the dates (From Mar 8, To Mar 10), press **Create**: saved. Back in the list, 13 requests.
4. **Days:** create another with Days `45`. **Expected:** **Enter a value between 1 and 30.**
5. **Reject:** open Lakshmi's **Bank work**, press **Edit**, set Status to `Rejected`, press **Save**. **Expected:** **Add a note that says why the request is rejected**. Add a note in the Notes table, Save: saved. Then check W3 in `test.http`: Rejected is now 3.

**Common errors**

| What you see | Fix |
| --- | --- |
| No Create or Edit button | The draft line must say `service.LeaveRequests` |
| The list is empty, no error | `return super.init()` is missing in `leave-service.js` |
| The rules don't run | The file must be `srv/leave-service.js`, the same name as `srv/leave-service.cds` |
| Your new request is gone | You saved a file, `cds watch` restarted, and the in-memory data loaded again from the CSV files |

### Check yourself (Friday)

1. Why is Employee a search dialog, and Leave type a dropdown?
2. You create a request in the app and don't press Create. Then you open `HRReportService.Requests`. Is it there? Why?
3. Rule 2 uses `notes?.length`. What would happen with `notes.length` when a request has no notes at all?

---

## Answers to Check yourself

**Monday**
1. `employee_ID` and `type_code`: the association name, an underscore, and the key of the target (`ID` of Employees, `code` of LeaveTypes).
2. 400, `Enter a value between 1 and 30.`: `@assert.range: [1, 30]` on `days`. (Tested.)
3. A note belongs to one request and means nothing without it. Delete the request, its notes go too. An employee lives on their own: deleting a request must never delete the employee.

**Tuesday**
1. `$select` picks **columns** (fields). `$filter` picks **rows**.
2. It isn't in the list of fields of the projection. Only the listed fields are exposed.
3. `{{hr}}/Requests?$filter=employeeName eq 'Kiran Das'`. One row, the rejected sick leave. (Or through LeaveService: `$filter=employee/name eq 'Kiran Das'`.)

**Wednesday**
1. His only request was Rejected, and the view counts only Approved.
2. Every selected field that isn't inside `count` or `sum` must be in `group by`. One row per type also means one `daysPerYear` per row.
3. IT has 7 days (Arjun 2, Sneha 5):

   ```cds
   @readonly
   entity DaysByDepartment as select from leave.LeaveRequests {
     key employee.department as department : String(50),
         sum(days)           as days       : Integer
   } where status = 'Approved'
     group by employee.department;
   ```

**Thursday**
1. `app/services.cds`, with `using from './requests/annotations';`. The generator wrote it.
2. In the list we only show the name. In the form, the agent **changes** the employee, so the field must be the one that's stored: `employee_ID`. On Friday, `Common.Text` shows the name on top of it.
3. The Dates section disappears: the facet points to `#Dates`, and that name no longer exists.

**Friday**
1. 3 leave types fit in a dropdown. A company can have hundreds of employees: a dialog lets you search.
2. No. It's still a draft (`IsActiveEntity=false`). Reports read only saved requests.
3. JavaScript stops with `Cannot read properties of undefined`. `?.` says: if `notes` is missing, don't go further.
