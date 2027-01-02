# Class 7, Topic 0: The starter project, an HR app

[All topics](README.md) · Next: [Topics 1 and 2: Login vs permission, users and roles](02-login-vs-permission.md) →

**New terms**
- **Security:** making sure each person can see and do only what they are allowed to.
- **Sensitive data:** information that can hurt someone if the wrong person sees it, like a salary or a medical reason.
- **Login name (user ID):** the short name a person types to sign in, for example `ravi`.

---

## 0.1 The story

**Asha** runs HR in a small company with 7 people. Salaries and leave requests are in one Excel file. Last month somebody forwarded the file, and everybody saw everybody's salary. Asha now wants an app.

| Person | Job | Login name | Manager |
| --- | --- | --- | --- |
| Asha Kulkarni | HR Officer | asha | |
| Vikram Shetty | Sales Manager | vikram | |
| Ravi Kumar | Sales Executive | ravi | Vikram |
| Sneha Patil | Sales Executive | sneha | Vikram |
| Latha Nair | IT Manager | latha | |
| Imran Shaikh | Developer | imran | Latha |
| Joseph Mathew | Support Engineer | joseph | Latha |

What each person **should** be able to do, by the end of this class:

| | Employee | Manager | HR |
| --- | --- | --- | --- |
| Leave requests | own only | own + own team | all |
| Approve or reject leave | no | own team only | yes, but never their own |
| Salaries | no | no | yes |

**Today the app checks none of this.** It works, but it has no security at all. Each topic closes one gap.

## 0.2 Create the project

```bash
cds init hr-app --nodejs
cd hr-app
npm install
code .
```

## 0.3 The data model: `db/schema.cds`

```cds
namespace hr;

using { cuid, managed } from '@sap/cds/common';

// N = New, A = Approved, R = Rejected
type LeaveStatus : String(1) enum {
  New      = 'N';
  Approved = 'A';
  Rejected = 'R';
}

entity Employees {
  key ID         : String(10);
      name       : String(100);
      department : String(50);
      jobTitle   : String(50);
      userId     : String(50);                // the login name of this employee
      manager    : Association to Employees;  // empty for HR and for managers
      salary     : Association to one Salaries on salary.employee = $self;
      leaves     : Association to many LeaveRequests on leaves.employee = $self;
}

entity Salaries {
  key ID            : String(10);
      employee      : Association to Employees;
      monthlySalary : Decimal(10, 2);         // in INR
}

entity LeaveRequests : cuid, managed {
  employee : Association to Employees @mandatory;
  fromDate : Date @mandatory;
  toDate   : Date @mandatory;
  reason   : String(200);
  status   : LeaveStatus default 'N';
}
```

What's in it:
- `Employees`: who works here. `manager` points to another employee, so we know who is in whose team.
- `Salaries`: one per employee, in **its own entity**. That way we can protect salaries without hiding the employee list.
- `LeaveRequests`: who, from when to when, why, and the status N, A or R.
- `userId`: the login name of the employee. **Today it is only text in a table.** Later it connects "the person who logged in" to "the row in Employees".

## 0.4 Sample data: `db/data/`

Create these three files.

**`db/data/hr-Employees.csv`**
```csv
ID;name;department;jobTitle;userId;manager_ID
E001;Asha Kulkarni;HR;HR Officer;asha;
E002;Vikram Shetty;Sales;Sales Manager;vikram;
E003;Ravi Kumar;Sales;Sales Executive;ravi;E002
E004;Sneha Patil;Sales;Sales Executive;sneha;E002
E005;Latha Nair;IT;IT Manager;latha;
E006;Imran Shaikh;IT;Developer;imran;E005
E007;Joseph Mathew;IT;Support Engineer;joseph;E005
```

**`db/data/hr-Salaries.csv`**
```csv
ID;employee_ID;monthlySalary
S001;E001;90000
S002;E002;150000
S003;E003;60000
S004;E004;65000
S005;E005;160000
S006;E006;85000
S007;E007;55000
```

**`db/data/hr-LeaveRequests.csv`**
```csv
ID;employee_ID;fromDate;toDate;reason;status
d1000000-0000-4000-8000-000000000001;E003;2027-01-04;2027-01-06;Sister's wedding;N
d1000000-0000-4000-8000-000000000002;E004;2027-01-11;2027-01-12;Medical check-up;N
d1000000-0000-4000-8000-000000000003;E006;2027-01-07;2027-01-08;Moving house;N
d1000000-0000-4000-8000-000000000004;E007;2027-01-18;2027-01-22;Visit to parents;N
d1000000-0000-4000-8000-000000000005;E002;2027-01-14;2027-01-15;Family function;N
d1000000-0000-4000-8000-000000000006;E005;2027-01-21;2027-01-22;Trip with children;N
d1000000-0000-4000-8000-000000000007;E003;2026-12-24;2026-12-24;Personal work;A
d1000000-0000-4000-8000-000000000008;E004;2026-12-28;2026-12-29;Short trip;R
```

The 8 leave requests at a glance:

| ID ends with | Employee | Dates | Status | Used later for |
| --- | --- | --- | --- | --- |
| 1 | Ravi (Sales) | 4 to 6 Jan | New | Vikram may approve it |
| 2 | Sneha (Sales) | 11 to 12 Jan | New | "Medical check-up": private, not for colleagues |
| 3 | Imran (IT) | 7 to 8 Jan | New | Vikram must **not** approve it |
| 4 | Joseph (IT) | 18 to 22 Jan | New | Latha may approve it |
| 5 | Vikram (manager) | 14 to 15 Jan | New | nobody approves their own leave |
| 6 | Latha (manager) | 21 to 22 Jan | New | nobody approves their own leave |
| 7 | Ravi | 24 Dec | Approved | already decided |
| 8 | Sneha | 28 to 29 Dec | Rejected | already decided |

## 0.5 The service: `srv/hr-service.cds`

```cds
using { hr as db } from '../db/schema';

service HRService {
  entity Employees     as projection on db.Employees;
  entity Salaries      as projection on db.Salaries;
  entity LeaveRequests as projection on db.LeaveRequests actions {
    // New -> Approved
    action approveLeave() returns LeaveRequests;
    // New -> Rejected
    action rejectLeave()  returns LeaveRequests;
  };
}

// the status changes only through the two actions
annotate HRService.LeaveRequests with {
  status @readonly;
};
```

- All three entities have full CRUD. **Nobody is asked who they are.**
- Two bound actions decide a leave request. `status` is `@readonly`, so it changes only through them.
- The URL is `/odata/v4/hr`.

> **Why `rejectLeave` and not just `reject`?** CAP services already have a method called `reject`. With an action of the same name, `cds watch` prints a warning: *custom action 'reject()' conflicts with method in base class*. A longer name avoids it.

## 0.6 The two actions: `srv/hr-service.js`

```js
import cds from '@sap/cds'

export default class HRService extends cds.ApplicationService {
  init() {
    const { LeaveRequests } = this.entities

    // HELPER: decide one leave request ('A' = approve, 'R' = reject)
    const decide = async (req, newStatus) => {
      const { ID } = req.params[0]                         // the request in the URL
      const leave = await SELECT.one.from(LeaveRequests, ID)
      if (!leave) return req.reject(404, 'Leave request not found')
      if (leave.status !== 'N') {
        return req.reject(409, `This request is already decided: status is ${leave.status}`)
      }
      await UPDATE(LeaveRequests, ID).with({ status: newStatus })
      return SELECT.one.from(LeaveRequests, ID)            // the changed request
    }

    this.on('approveLeave', 'LeaveRequests', (req) => decide(req, 'A'))
    this.on('rejectLeave',  'LeaveRequests', (req) => decide(req, 'R'))

    return super.init()
  }
}
```

- Approve and reject do the same steps, so one helper, `decide`, does the work for both.
- It checks the **status** of the request. It doesn't check **who** is asking. That is what this class adds.

## 0.7 The Fiori screens: `srv/annotations.cds`

```cds
using { HRService } from './hr-service';

// labels
annotate HRService.Employees with {
  ID         @title: 'Employee No';
  name       @title: 'Name';
  department @title: 'Department';
  jobTitle   @title: 'Job Title';
  userId     @title: 'Login Name';
};
annotate HRService.Salaries with {
  monthlySalary @title: 'Monthly Salary (INR)';
};
annotate HRService.LeaveRequests with {
  fromDate @title: 'From';
  toDate   @title: 'To';
  reason   @title: 'Reason';
  status   @title: 'Status';
};

// list pages
annotate HRService.Employees with @(
  UI.HeaderInfo: { TypeName: 'Employee', TypeNamePlural: 'Employees', Title: { Value: name } },
  UI.LineItem: [
    { Value: ID },
    { Value: name },
    { Value: department },
    { Value: jobTitle },
    { Value: manager.name, Label: 'Manager' }
  ]
);
annotate HRService.Salaries with @(
  UI.HeaderInfo: { TypeName: 'Salary', TypeNamePlural: 'Salaries', Title: { Value: employee.name } },
  UI.LineItem: [
    { Value: employee.name, Label: 'Employee' },
    { Value: employee.department, Label: 'Department' },
    { Value: monthlySalary }
  ]
);
annotate HRService.LeaveRequests with @(
  UI.HeaderInfo: {
    TypeName      : 'Leave Request',
    TypeNamePlural: 'Leave Requests',
    Title         : { Value: employee.name },
    Description   : { Value: reason }
  },
  UI.SelectionFields: [ status, fromDate ],
  UI.LineItem: [
    { Value: employee.name, Label: 'Employee' },
    { Value: employee.manager.name, Label: 'Manager' },
    { Value: fromDate },
    { Value: toDate },
    { Value: reason, ![@UI.Importance]: #High },   // High = show it on small screens too
    { Value: status, ![@UI.Importance]: #High },
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.approveLeave', Label: 'Approve' },
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.rejectLeave',  Label: 'Reject' }
  ],
  UI.Identification: [
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.approveLeave', Label: 'Approve' },
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.rejectLeave',  Label: 'Reject' }
  ],
  UI.FieldGroup #Main: { Data: [
    { Value: employee.name, Label: 'Employee' },
    { Value: employee.department, Label: 'Department' },
    { Value: fromDate },
    { Value: toDate },
    { Value: reason },
    { Value: status }
  ]},
  UI.Facets: [
    { $Type: 'UI.ReferenceFacet', Label: 'General', Target: '@UI.FieldGroup#Main' }
  ]
);

// read the status again after each button
annotate HRService.LeaveRequests with actions {
  @Common.SideEffects: { TargetProperties: ['in/status'] }
  approveLeave;
  @Common.SideEffects: { TargetProperties: ['in/status'] }
  rejectLeave;
};
```

- Three list pages: Employees, Salaries, Leave Requests.
- **Approve** and **Reject** buttons on the leave list and on the leave object page.
- No draft in this project, so there is no Create or Edit button. We create leave requests from `test.http`.

## 0.8 The test file: `test.http`

```http
@server = http://localhost:4004
@svc = {{server}}/odata/v4/hr

### 1. All employees, with their manager
GET {{svc}}/Employees?$expand=manager($select=name)

### 2. All salaries
GET {{svc}}/Salaries

### 3. All leave requests, with the employee's name
GET {{svc}}/LeaveRequests?$expand=employee($select=name)&$orderby=fromDate

### 4. Approve Ravi's leave (4 to 6 Jan)
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000001)/HRService.approveLeave
Content-Type: application/json

{}

### 5. Approve it again
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000001)/HRService.approveLeave
Content-Type: application/json

{}

### 6. Reject Imran's leave (7 to 8 Jan)
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000003)/HRService.rejectLeave
Content-Type: application/json

{}

### 7. A new leave request for Joseph
POST {{svc}}/LeaveRequests
Content-Type: application/json

{
  "employee_ID": "E007",
  "fromDate": "2027-02-01",
  "toDate": "2027-02-02",
  "reason": "Bank work"
}
```

## 0.9 Prove it

```bash
cds watch
```

In the terminal, look for `serving HRService` with `impl: 'srv/hr-service.js'`, and also this line: `using auth strategy { kind: 'mocked' }`. We come back to it in Topic 2.

| Request | Expected result |
| --- | --- |
| 1. Employees | `200`, 7 employees; Ravi's manager is Vikram Shetty |
| 2. Salaries | `200`, **all 7 salaries**, without any login |
| 3. Leave requests | `200`, 8 requests; the first is Ravi, 24 Dec |
| 4. Approve Ravi | `200`, `"status": "A"` |
| 5. Approve again | `409` "This request is already decided: status is A" |
| 6. Reject Imran | `200`, `"status": "R"` |
| 7. New request | `201`, `"status": "N"`, `"createdBy": "anonymous"` |

> **`anonymous`** means "somebody, we don't know who". CAP fills `createdBy` with the logged-in user, and today nobody logs in.

**In Fiori:** open `http://localhost:4004` and click **Fiori preview** next to `LeaveRequests`. Tick Sneha's "Medical check-up" row and press **Approve**: the status changes from N to A (`images/topic-00-leave-approved.png`). Then open the preview for `Salaries`: everyone's salary is there (`images/topic-00-salaries.png`).

> On a small window, Fiori hides the dates to save space. Press **Show More per Row** above the table, or make the window wider.

> `cds watch` keeps the data in memory. Save any file (or restart) to start again with fresh sample data.

---

**Common mistakes**
- **Thinking `userId` is a login.** It is only text in a table. Nobody can sign in with it yet.
- **Mixing up job and role.** "Sales Manager" in `jobTitle` is information about a person. A **role** is a permission name that we give to a login. Writing "Manager" in the table gives nobody any rights.
- **CSV file names:** `hr-Employees.csv`, not `Employees.csv`. The namespace `hr` comes first.
- **"It's only on my laptop, so it's safe."** The same code would run on a server. Security belongs in the app, not in the place where it runs.

---

[All topics](README.md) · Next: [Topics 1 and 2: Login vs permission, users and roles](02-login-vs-permission.md) →
