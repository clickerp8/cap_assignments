# Class 7, Topic 9: The same Fiori app, three users

[← Topic 8: Checks in code with req.user](08-checks-in-code.md) · [All topics](README.md) · Next: [Topic 10: i18n, the same app in Hindi, Telugu and German](10-i18n.md) →

**New terms**
- **Calculated field:** a field that isn't stored. The database works it out each time somebody reads.
- **`case when … then … else … end`:** "if … then … otherwise …", written inside a query.

---

## 9.1 The story

Ravi calls Asha: "The Approve button is broken. It always says *Forbidden*."

It isn't broken. It's just not for him. But Ravi is right about one thing: **a good app doesn't offer what you can't do.** He should see that before he clicks.

The data is already safe. Today we make the screen polite.

## 9.2 The idea: the server tells the screen

Fiori doesn't know our rules. The server does. So for each leave request, the server answers two questions about **the person who is asking**:

| Field | Question |
| --- | --- |
| `canDecide` | May I approve or reject it? |
| `canWithdraw` | May I withdraw it? |

The buttons then only have to look at a yes or no.

## 9.3 Two calculated fields in the service

In `srv/hr-service.cds`, replace the entity `LeaveRequests`:

```cds
  entity LeaveRequests as projection on db.LeaveRequests {
    *,
    // may I decide it? only if it is New and not my own
    (case when status = 'N' and employee.userId <> $user then true else false end) as canDecide : Boolean,
    // may I withdraw it? only if it is New and my own
    (case when status = 'N' and employee.userId = $user then true else false end) as canWithdraw : Boolean
  } actions {
    // New -> Approved
    action approveLeave() returns LeaveRequests;
    // New -> Rejected
    action rejectLeave()  returns LeaveRequests;
  };
```

- `*` means: all the normal fields, as before.
- `$user` works here too. So the **same** request gives `true` for Vikram and `false` for Ravi.
- `<>` means "not equal".
- Nobody can send these fields. They're calculated, and CAP ignores them in the input.

**Why is there no word about managers or HR?** Because of Topics 5 and 6, each person only gets the rows that concern them:
- Ravi sees only his own requests, so "not my own" is never true. `canDecide` is always `false` for him.
- Vikram sees his own and his team's. The team's New ones are `true`.
- Asha sees all.

## 9.4 Connect the buttons

In `srv/annotations.cds`, replace the last block (`// read the status again after each button`) with this:

```cds
// after each button: read the status and the two yes/no fields again
annotate HRService.LeaveRequests with actions {
  @Core.OperationAvailable: ( $self.canDecide )
  @Common.SideEffects: { TargetProperties: ['in/status', 'in/canDecide', 'in/canWithdraw'] }
  approveLeave;
  @Core.OperationAvailable: ( $self.canDecide )
  @Common.SideEffects: { TargetProperties: ['in/status', 'in/canDecide', 'in/canWithdraw'] }
  rejectLeave;
};

// helper fields for the buttons, not for the user
annotate HRService.LeaveRequests with {
  canDecide   @UI.Hidden;
  canWithdraw @UI.Hidden;
};
```

- **`@Core.OperationAvailable`**, known from Class 6: the button is active only if the value is true. `$self` is the selected request.
- **Side effects:** after a click, Fiori reads the status and our two fields again, so the buttons turn grey at once.
- **`@UI.Hidden`:** the two fields are for the buttons. Users don't need to see them.

## 9.5 Two new buttons: Ask for leave and Withdraw

Ravi can ask for leave and withdraw it only from `test.http`. On the screen there is no button for it. Fiori's own **Create** button needs *draft* (Fiori saves your half-finished work), and this project has no draft. So we use what we know from Class 6: **actions with a button**.

**1. `srv/hr-service.cds`:** add `withdrawLeave` below `rejectLeave`, and `requestLeave` after the closing `};` of `LeaveRequests`:

```cds
    // take back my own request
    action withdrawLeave();
  };

  // ask for leave, with a button in Fiori
  @requires: 'Employee'
  action requestLeave(fromDate : Date not null, toDate : Date not null, reason : String(200)) returns LeaveRequests;
```

- `withdrawLeave` is **bound**: it belongs to one leave request.
- `requestLeave` is **unbound**: the request doesn't exist yet. It isn't part of an entity, so it gets its own lock with `@requires`.

In the `@restrict` list, **replace** the `DELETE` line. The same people may now use the button, for the same rows:

```cds
  { grant: ['DELETE', 'withdrawLeave'], to: 'Employee', where: (employee.userId = $user and status = 'N') },
```

**2. `srv/hr-service.js`:** add two handlers above `whoAmI`:

```js
    // ask for leave: create it through our own service, so all rules and checks run
    this.on('requestLeave', async (req) => {
      const { fromDate, toDate, reason } = req.data
      const ID = cds.utils.uuid()
      await this.create(LeaveRequests).entries({ ID, fromDate, toDate, reason })
      return SELECT.one.from(LeaveRequests, ID)            // the new request
    })

    // withdraw: delete it through our own service, so the DELETE rule is checked too
    this.on('withdrawLeave', 'LeaveRequests', async (req) => {
      const { ID } = req.params[0]
      await this.delete(LeaveRequests, ID)
    })
```

> **`this.create` and not `INSERT`:** `this` is our own service. So the request goes through the front door, and our handler from Topic 8 fills in the employee. With `INSERT` we would go straight to the database, and the employee would be empty.

**3. `srv/annotations.cds`:** in `UI.LineItem` of `LeaveRequests`, add two buttons after Reject (don't forget the comma after Reject):

```cds
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.withdrawLeave', Label: 'Withdraw' },
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.EntityContainer/requestLeave', Label: 'Ask for leave' }
```

In the block `annotate … with actions`, add this after `rejectLeave;`:

```cds
  // the row is gone afterwards, so read the whole list again
  @Core.OperationAvailable: ( $self.canWithdraw )
  @Common.SideEffects: { TargetEntities: ['/HRService.EntityContainer/LeaveRequests'] }
  withdrawLeave;
```

And at the end of the file:

```cds
// the popup of "Ask for leave", and read the list again afterwards
annotate HRService.requestLeave with @Common.SideEffects: {
  TargetEntities: ['/HRService.EntityContainer/LeaveRequests']
} (
  fromDate @title: 'From',
  toDate   @title: 'To',
  reason   @title: 'Reason'
);

// we have our own Withdraw button, so hide Fiori's Delete button
annotate HRService.LeaveRequests with @UI.DeleteHidden: true;
```

- **The popup comes for free.** The action has parameters, so Fiori asks for them.
- **`EntityContainer/`** in the button is for unbound actions.

## 9.6 The requests

Add these to `test.http`:

```http
######## Topic 9: what may I do? ########

### 71. Vikram: what may I do with each request?
GET {{svc}}/LeaveRequests?$select=reason,status,canDecide,canWithdraw
Authorization: Basic vikram:welcome

### 72. Ravi: what may I do with each request?
GET {{svc}}/LeaveRequests?$select=reason,status,canDecide,canWithdraw
Authorization: Basic ravi:welcome

### 73. Ravi ignores the screen and calls the action directly
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000001)/HRService.approveLeave
Authorization: Basic ravi:welcome
Content-Type: application/json

{}

### 74. Ravi asks for leave, as the Fiori button does
POST {{svc}}/requestLeave
Authorization: Basic ravi:welcome
Content-Type: application/json

{ "fromDate": "2027-02-15", "toDate": "2027-02-16", "reason": "Visit to parents" }

### 75. Ravi withdraws his New request
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000001)/HRService.withdrawLeave
Authorization: Basic ravi:welcome
Content-Type: application/json

{}

### 76. Ravi withdraws his approved request
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000007)/HRService.withdrawLeave
Authorization: Basic ravi:welcome
Content-Type: application/json

{}

### 77. Ravi withdraws Sneha's request
POST {{svc}}/LeaveRequests(d1000000-0000-4000-8000-000000000002)/HRService.withdrawLeave
Authorization: Basic ravi:welcome
Content-Type: application/json

{}
```

Request 71 shows what Fiori gets for Vikram:

| Reason | Status | `canDecide` | `canWithdraw` |
| --- | --- | --- | --- |
| Sister's wedding (Ravi) | N | `true` | `false` |
| Medical check-up (Sneha) | N | `true` | `false` |
| Family function (his own) | N | `false` | `true` |
| Personal work (Ravi) | A | `false` | `false` |
| Short trip (Sneha) | R | `false` | `false` |

## 9.7 Prove it in Fiori

Open a private window for each user and the Fiori preview for `LeaveRequests`. Select a row and look at the buttons. Close all private windows before you change the user.

| User | List | Approve, Reject | Withdraw | Picture |
| --- | --- | --- | --- | --- |
| `ravi` | 2 | always grey | active for "Sister's wedding" | `images/topic-09-ravi.png` |
| `vikram` | 5 | active for "Sister's wedding" and "Medical check-up" | active for "Family function" | `images/topic-09-vikram.png` |
| `asha` | 8 (9 in the picture, with one of her own) | active for every New request except her own | active only for her own New request | `images/topic-09-asha.png` |

**Ask for leave** is active for everybody, without selecting a row.

**Now the whole story as Ravi:**
1. Press **Ask for leave**. Enter 15 Feb 2027, 16 Feb 2027 and "Visit to parents" (`images/topic-09-ask-for-leave.png`).
2. Press **Ask for leave** in the popup. The list shows **Leave Requests (3)**, and the new one has Ravi's name. He never typed it.
3. Select **only** the new request and press **Withdraw**. It's gone, and the list shows 2 again.

> Withdraw works on **all** selected rows, so look at the check marks first.

Three people, one app, three different screens. There is no `if (user is …)` on the screen side.

> Asha has no request in the sample data. Press **Ask for leave** as Asha, then she has one.

## 9.8 Comfort is not protection

Now Ravi ignores the screen and calls the actions directly. Start with fresh data (save any file):

| Request | Result |
| --- | --- |
| 73. Approve his own leave | `403` |
| 74. Ask for leave | `200`, with `"employee_ID": "E003"` |
| 75. Withdraw his New request | `204`, gone |
| 76. Withdraw his approved request | `403` |
| 77. Withdraw Sneha's request | `403` |

| Layer | Job | If it's missing |
| --- | --- | --- |
| Service: `@requires`, `@restrict`, code | **protects** the data | anybody can do anything |
| Screen: grey buttons | **helps** the user | annoying, but safe |

Hiding something on the screen protects nothing, because anybody can still call the service. So we did it in the right order: **protect first, then make it pretty.**

> HR may delete any request through the service, but the Withdraw button is active only for Asha's own. A screen may be stricter than the service. It must never be the only thing that is strict.

## 9.9 Files at the end of this topic

**`srv/hr-service.cds`**
```cds
using { hr as db } from '../db/schema';

// only people who have logged in may enter
@requires: 'authenticated-user'
service HRService {
  // no way from here to salaries or leave requests
  entity Employees     as projection on db.Employees excluding { salary, leaves };
  entity Salaries      as projection on db.Salaries;
  entity LeaveRequests as projection on db.LeaveRequests {
    *,
    // may I decide it? only if it is New and not my own
    (case when status = 'N' and employee.userId <> $user then true else false end) as canDecide : Boolean,
    // may I withdraw it? only if it is New and my own
    (case when status = 'N' and employee.userId = $user then true else false end) as canWithdraw : Boolean
  } actions {
    // New -> Approved
    action approveLeave() returns LeaveRequests;
    // New -> Rejected
    action rejectLeave()  returns LeaveRequests;
    // take back my own request
    action withdrawLeave();
  };

  // ask for leave, with a button in Fiori
  @requires: 'Employee'
  action requestLeave(fromDate : Date not null, toDate : Date not null, reason : String(200)) returns LeaveRequests;

  // who does the server think I am?
  function whoAmI() returns UserInfo;

  // what whoAmI() sends back
  type UserInfo {
    id    : String;
    roles : many String;
  }
}

// the status changes only through the two actions
annotate HRService.LeaveRequests with {
  status @readonly;
};

// who may do what (only what is granted is allowed)
annotate HRService.Employees with @restrict: [
  { grant: 'READ', to: 'Employee' },
  { grant: '*',    to: 'HR' }
];

annotate HRService.Salaries with @restrict: [
  { grant: '*', to: 'HR' }
];

annotate HRService.LeaveRequests with @restrict: [
  // ask for leave
  { grant: 'CREATE', to: 'Employee' },
  // see only my own requests
  { grant: 'READ',   to: 'Employee', where: (employee.userId = $user) },
  // withdraw my own request, while it is still New
  { grant: ['DELETE', 'withdrawLeave'], to: 'Employee', where: (employee.userId = $user and status = 'N') },
  // see and decide the requests of my own team
  { grant: ['READ', 'approveLeave', 'rejectLeave'], to: 'Manager', where: (employee.manager.userId = $user) },
  { grant: '*', to: 'HR' }
];
```

**`srv/hr-service.js`**
```js
import cds from '@sap/cds'

export default class HRService extends cds.ApplicationService {
  init() {
    const { Employees, LeaveRequests } = this.entities

    // a new leave request belongs to the person who is logged in
    this.before('CREATE', 'LeaveRequests', async (req) => {
      if (req.user.is('HR') && req.data.employee_ID) return   // HR may ask for somebody else
      const me = await SELECT.one.from(Employees).where({ userId: req.user.id })
      if (!me) return req.reject(403, 'Your login does not belong to an employee')
      req.data.employee_ID = me.ID
    })

    // HELPER: decide one leave request ('A' = approve, 'R' = reject)
    const decide = async (req, newStatus) => {
      const { ID } = req.params[0]                         // the request in the URL
      const leave = await SELECT.one.from(LeaveRequests, ID)
        .columns('status', 'employee.userId as owner')     // owner = login name of the employee
      if (!leave) return req.reject(404, 'Leave request not found')
      if (leave.owner === req.user.id) {
        return req.reject(403, 'You cannot decide your own leave request')
      }
      if (leave.status !== 'N') {
        return req.reject(409, `This request is already decided: status is ${leave.status}`)
      }
      await UPDATE(LeaveRequests, ID).with({ status: newStatus })
      return SELECT.one.from(LeaveRequests, ID)            // the changed request
    }

    this.on('approveLeave', 'LeaveRequests', (req) => decide(req, 'A'))
    this.on('rejectLeave',  'LeaveRequests', (req) => decide(req, 'R'))

    // ask for leave: create it through our own service, so all rules and checks run
    this.on('requestLeave', async (req) => {
      const { fromDate, toDate, reason } = req.data
      const ID = cds.utils.uuid()
      await this.create(LeaveRequests).entries({ ID, fromDate, toDate, reason })
      return SELECT.one.from(LeaveRequests, ID)            // the new request
    })

    // withdraw: delete it through our own service, so the DELETE rule is checked too
    this.on('withdrawLeave', 'LeaveRequests', async (req) => {
      const { ID } = req.params[0]
      await this.delete(LeaveRequests, ID)
    })

    // FUNCTION: tell the caller who they are for the server
    this.on('whoAmI', (req) => ({
      id: req.user.id,                                     // the login name
      roles: ['Employee', 'Manager', 'HR'].filter((role) => req.user.is(role))
    }))

    return super.init()
  }
}
```

**`srv/annotations.cds`**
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
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.rejectLeave',  Label: 'Reject' },
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.withdrawLeave', Label: 'Withdraw' },
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.EntityContainer/requestLeave', Label: 'Ask for leave' }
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

// after each button: read the status and the two yes/no fields again
annotate HRService.LeaveRequests with actions {
  @Core.OperationAvailable: ( $self.canDecide )
  @Common.SideEffects: { TargetProperties: ['in/status', 'in/canDecide', 'in/canWithdraw'] }
  approveLeave;
  @Core.OperationAvailable: ( $self.canDecide )
  @Common.SideEffects: { TargetProperties: ['in/status', 'in/canDecide', 'in/canWithdraw'] }
  rejectLeave;
  // the row is gone afterwards, so read the whole list again
  @Core.OperationAvailable: ( $self.canWithdraw )
  @Common.SideEffects: { TargetEntities: ['/HRService.EntityContainer/LeaveRequests'] }
  withdrawLeave;
};

// the popup of "Ask for leave", and read the list again afterwards
annotate HRService.requestLeave with @Common.SideEffects: {
  TargetEntities: ['/HRService.EntityContainer/LeaveRequests']
} (
  fromDate @title: 'From',
  toDate   @title: 'To',
  reason   @title: 'Reason'
);

// we have our own Withdraw button, so hide Fiori's Delete button
annotate HRService.LeaveRequests with @UI.DeleteHidden: true;

// helper fields for the buttons, not for the user
annotate HRService.LeaveRequests with {
  canDecide   @UI.Hidden;
  canWithdraw @UI.Hidden;
};
```

---

**What to remember**
1. The server knows the rules. Let it send yes/no fields to the screen.
2. `$user` also works in calculated fields.
3. Grey buttons help the user. They don't protect anything.
4. A new action needs its own rule: `@restrict` if it's bound, `@requires` if it's unbound.

**Common mistakes**
- **Forgetting `withdrawLeave` in the `@restrict` list:** the button is active, but every employee gets `403`.
- **The whole condition in the button:** `@Core.OperationAvailable: ( $self.status = 'N' and … )` starts without an error, but in our test the buttons stayed grey for everybody. Put the condition into one calculated field.
- **Forgetting the side effects:** after Approve, the button stays active until you load the page again.
- **Removing the `@restrict` rules, "because the button is grey now".** Then request 73 works for Ravi!
- **Testing with an old login.** If Ravi suddenly sees 8 requests, you are still Asha. Close all private windows.

---

[← Topic 8: Checks in code with req.user](08-checks-in-code.md) · [All topics](README.md) · Next: [Topic 10: i18n, the same app in Hindi, Telugu and German](10-i18n.md) →
