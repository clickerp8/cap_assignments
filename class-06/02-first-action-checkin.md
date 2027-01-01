# Class 6, Topic 2: checkIn(), our first action

[← Topic 1: Why CRUD isn't enough: actions and functions](01-why-crud-is-not-enough.md) · [All topics](README.md) · Next: [Topic 3: cancel(reason), an action with a parameter and its own result](03-cancel-with-reason.md) →

**New terms**
- **Action:** a named business step that changes data. The client calls it with **POST**.
- **Bound action:** an action that belongs to **one record**. Its URL starts with that record: `/Bookings(…)/checkIn`.
- **`req.params`:** the keys from the URL. For a bound action, `req.params[0]` is the record it was called on, for example `{ ID: '…004' }`.
- **`returns`:** what the action sends back. `returns Bookings` means: one booking.

---

## 2.1 The story

Rohan Das (BK-2026-004) is at the front desk. Instead of editing the booking and typing `I`, the receptionist should press one button: **Check in**. Let's build that step.

## 2.2 Step 1: describe the action in CDS

In `srv/hotel-service.cds`, give `Bookings` an `actions { }` block:

```cds
  entity Bookings as projection on db.Bookings actions {
    // the guest has arrived: Booked -> Checked in
    action checkIn() returns Bookings;
  };
```

- `actions { … }` after the entity: the actions **bound** to a booking.
- `checkIn()`: empty brackets, no input needed. The booking in the URL is all we need.
- `returns Bookings`: we send back the changed booking.
- Mind the `;` after the closing `}`.

Save. Open `http://localhost:4004/odata/v4/hotel/$metadata` and search for `checkIn`:

```xml
<Action Name="checkIn" IsBound="true" EntitySetPath="in">
  <Parameter Name="in" Type="HotelService.Bookings"/>
  <ReturnType Type="HotelService.Bookings"/>
</Action>
```

`IsBound="true"` means bound to one booking. CAP added the parameter `in` itself: that is the booking.

Try it now, before writing any code:

```http
### 13. Check in Rohan
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000004)/checkIn
Content-Type: application/json

{}
```

Result: `501` "Service "HotelService" has no handler for "checkIn HotelService.Bookings"". CAP knows the step exists, but not what it does. That's our job.
## 2.3 Step 2: write the handler

In `srv/hotel-service.js`, add this above `return super.init()`:

```js
    // ACTION: check in one booking
    this.on('checkIn', 'Bookings', async (req) => {
      const { ID } = req.params[0]                       // the booking in the URL
      const booking = await SELECT.one.from(Bookings, ID)
      if (!booking) return req.reject(404, 'Booking not found')
      if (booking.status !== 'B') {
        return req.reject(409, `Booking ${booking.bookingNo} cannot be checked in: status is ${booking.status}`)
      }
      await UPDATE(Bookings, ID).with({ status: 'I' })
      return SELECT.one.from(Bookings, ID)               // the changed booking
    })
```

Line by line:
1. `this.on('checkIn', 'Bookings', …)`: **on**, because we do the work ourselves. CAP has no default for an action.
2. `req.params[0]`: the booking from the URL. We take its `ID`.
3. Read the booking. If it isn't there: `404`.
4. **The rule for this step:** only a Booked booking can be checked in. Otherwise `409`.
5. Change the status.
6. Return the booking, so the caller sees `"status": "I"` at once.
## 2.4 Prove it

Save (fresh data) and add these requests:

```http
### 14. Check in Rohan again
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000004)/checkIn
Content-Type: application/json

{}

### 15. Check in Ananya, who has already checked out
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000001)/checkIn
Content-Type: application/json

{}

### 16. A booking that doesn't exist
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000099)/checkIn
Content-Type: application/json

{}

### 17. GET instead of POST
GET {{svc}}/Bookings(b1000000-0000-4000-8000-000000000004)/checkIn
```

| Request | Result |
| --- | --- |
| 13. Check in Rohan | `200`, the booking with `"status": "I"` |
| 14. Again | `409` "Booking BK-2026-004 cannot be checked in: status is I" |
| 15. Ananya (O) | `409` "… cannot be checked in: status is O" |
| 16. Unknown booking | `404` "Booking not found" |
| 17. GET | `405` "Method Not Allowed": an action is always POST |

> `/Bookings(…)/HotelService.checkIn` (the long name) works too. We use the short one.
## 2.5 The Check in button in Fiori

The same action, now as a button. In `srv/annotations.cds`:

**1. A button in the list:** add one line at the end of `UI.LineItem` (after `{ Value: status }`, mind the comma):

```cds
    { Value: status },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkIn', Label: 'Check in' }
  ],
```

**2. A button on the object page, and refresh after the click:** add at the end of the file:

```cds
// buttons on the object page (top right)
annotate HotelService.Bookings with @(
  UI.Identification: [
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkIn', Label: 'Check in' }
  ]
);

// refresh the booking after the action
annotate HotelService.Bookings with actions {
  @Common.SideEffects: { TargetProperties: ['in/status'] }
  checkIn;
};
```

- `UI.DataFieldForAction`: "show a button that calls this action". `Action` needs the **full name** `HotelService.checkIn`.
- `UI.LineItem` puts it above the list table (select a row first). `UI.Identification` puts it top right on the object page.
- **Side effects:** tells Fiori "after `checkIn`, read `status` again". `in` is the booking the action ran on. Without it, the page still shows `B` until you refresh.

**Side effects, the syntax:**

```cds
annotate <Service>.<Entity> with actions {
  @Common.SideEffects: {
    TargetProperties: ['in/<field>', 'in/<field>'],   // fields to read again
    TargetEntities  : ['in/<association>']            // a whole list to read again, e.g. 'in/invoices'
  }
  <actionName>;
};
```

- `in` is the record the button was pressed on (the action's hidden first parameter, as in `$metadata`).
- Use `TargetProperties` for fields of the record, `TargetEntities` for a list below it. We'll use `in/invoices` at check-out.
- One block per action. Several actions go in the same `annotate … with actions { }`.

**Try it:** Fiori preview, open **BK-2026-004**, press **Check in**. Status changes to `I` (`images/topic-02-after-checkin.png`). Press it again: an **Error** popup "Booking BK-2026-004 cannot be checked in: status is I" (`images/topic-02-checkin-again.png`). It's the same `409` as request 14, from the same handler.

> **One action, two ways in:** `POST …/checkIn` in `test.http` and the button in Fiori call the **same** handler. We wrote the rule once.
## 2.6 Close the Edit way

The Check in button works. But in Fiori you can still press **Edit** and type any letter into Status, the way we did in Topic 1. That way skips every rule in our action:

```
  Button:  POST …/checkIn        ──► our action ──► rule "only B" ──► status I
  Edit:    Save with status "O"  ──► CAP's UPDATE ─────────────────► status O   (no rule!)
```

**Why make status `@readonly`?**
- **The rules live in the action.** If Edit can still change the status, it skips them.
- **One way in:** every status change goes through a named step, so it's easy to find, test and later protect with permissions.

In `srv/hotel-service.cds`, at the end:

```cds
// close the Edit way: status changes only through actions
annotate HotelService.Bookings with {
  status @readonly;
};
```

Save and check both ways:

| Try | Result |
| --- | --- |
| Fiori: **Edit** a booking | **Status** is shown as plain text, not an input field (`images/topic-02-status-readonly.png`) |
| `test.http`: PATCH `{ "status": "O" }` on BK-2026-005 | `200`, but `"status": "B"`: CAP **ignores** the field |
| **Check in** button / `POST …/checkIn` | still works: `"status": "I"` |

`@readonly` doesn't mean "nobody can change it". It means "**the client** can't send it". Our own code inside the action still can.

> **"If status is read-only, how can the action change it?"** `@readonly` is checked at the **front door**, where requests from outside (`test.http`, Fiori) come in: CAP removes `status` from the incoming data before any handler sees it. Our action's `UPDATE(Bookings, ID).with({ status: 'I' })` doesn't come through that door. It is our own code, running **inside** the server, and it goes straight to the database. Think of a hotel: guests can't write in the hotel register, but the receptionist can.

## 2.7 What we gained

Back to the reasons from Topic 1. With one action we already got:
- **Intent:** the call says `checkIn`, not "status = I".
- **Encapsulated logic:** the rule "only Booked" lives inside the step.
- **Fiori support:** a **Check in** button, with no UI code.

## 2.8 Files at the end of this topic

**`srv/hotel-service.cds`**
```cds
using { hotel as db } from '../db/schema';

service HotelService {
  entity Bookings as projection on db.Bookings actions {
    // the guest has arrived: Booked -> Checked in
    action checkIn() returns Bookings;
  };
  entity Invoices as projection on db.Invoices;
  @readonly entity RoomTypes as projection on db.RoomTypes;
  @readonly entity Rooms     as projection on db.Rooms;
  @readonly entity Guests    as projection on db.Guests;
}

// close the Edit way: status changes only through actions
annotate HotelService.Bookings with {
  status @readonly;
};
```

**`srv/hotel-service.js`**
```js
import cds from '@sap/cds'

export default class HotelService extends cds.ApplicationService {
  init() {
    const { Bookings } = this.entities

    // give each new booking the next number: BK-2027-001, BK-2027-002, ...
    this.before('CREATE', 'Bookings', async (req) => {
      const year = new Date().getFullYear()
      const last = await SELECT.one.from(Bookings)
        .columns('bookingNo')
        .where({ bookingNo: { like: `BK-${year}-%` } })
        .orderBy('bookingNo desc')
      const lastNumber = last ? Number(last.bookingNo.slice(-3)) : 0
      req.data.bookingNo = `BK-${year}-${String(lastNumber + 1).padStart(3, '0')}`
    })

    // check-out must be after check-in
    this.before(['CREATE', 'UPDATE'], 'Bookings', (req) => {
      const { checkInDate, checkOutDate } = req.data
      if (checkInDate && checkOutDate && checkOutDate <= checkInDate) {
        req.error(400, 'Check-out date must be after the check-in date')
      }
    })

    // ACTION: check in one booking
    this.on('checkIn', 'Bookings', async (req) => {
      const { ID } = req.params[0]                       // the booking in the URL
      const booking = await SELECT.one.from(Bookings, ID)
      if (!booking) return req.reject(404, 'Booking not found')
      if (booking.status !== 'B') {
        return req.reject(409, `Booking ${booking.bookingNo} cannot be checked in: status is ${booking.status}`)
      }
      await UPDATE(Bookings, ID).with({ status: 'I' })
      return SELECT.one.from(Bookings, ID)               // the changed booking
    })

    return super.init()
  }
}
```

**`srv/annotations.cds`**
```cds
using { HotelService } from './hotel-service';

annotate HotelService.Bookings with {
  bookingNo    @title: 'Booking No';
  guest        @title: 'Guest';
  room         @title: 'Room';
  checkInDate  @title: 'Check-in';
  checkOutDate @title: 'Check-out';
  guests       @title: 'Guests';
  status       @title: 'Status';
};

annotate HotelService.Invoices with {
  invoiceNo  @title: 'Invoice No';
  nights     @title: 'Nights';
  roomAmount @title: 'Room Amount (INR)';
  tax        @title: 'Tax (INR)';
  total      @title: 'Total (INR)';
};

annotate HotelService.Bookings with @(
  UI.HeaderInfo: {
    TypeName      : 'Booking',
    TypeNamePlural: 'Bookings',
    Title         : { Value: bookingNo },
    Description   : { Value: guest.name }
  },
  UI.SelectionFields: [ status, room_number, checkInDate ],
  UI.LineItem: [
    { Value: bookingNo },
    { Value: guest.name, Label: 'Guest' },
    { Value: room_number, Label: 'Room' },
    { Value: room.type.name, Label: 'Room Type' },
    { Value: checkInDate },
    { Value: checkOutDate },
    { Value: status },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkIn', Label: 'Check in' }
  ],
  UI.FieldGroup #Main: { Data: [
    { Value: guest_ID, Label: 'Guest' },
    { Value: room_number, Label: 'Room' },
    { Value: checkInDate },
    { Value: checkOutDate },
    { Value: guests },
    { Value: status }
  ]},
  UI.Facets: [
    { $Type: 'UI.ReferenceFacet', Label: 'General',  Target: '@UI.FieldGroup#Main' },
    { $Type: 'UI.ReferenceFacet', Label: 'Invoices', Target: 'invoices/@UI.LineItem' }
  ]
);

annotate HotelService.Invoices with @(
  UI.LineItem: [
    { Value: invoiceNo },
    { Value: nights },
    { Value: roomAmount },
    { Value: tax },
    { Value: total }
  ]
);
// Fiori: Create and Edit buttons need draft
annotate HotelService.Bookings with @odata.draft.enabled;
annotate HotelService.Bookings with {
  bookingNo @readonly;   // given by our handler
};

// buttons on the object page (top right)
annotate HotelService.Bookings with @(
  UI.Identification: [
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkIn', Label: 'Check in' }
  ]
);

// refresh the booking after the action
annotate HotelService.Bookings with actions {
  @Common.SideEffects: { TargetProperties: ['in/status'] }
  checkIn;
};
```

---

**Common mistakes**
- **`501` "has no handler for "checkIn HotelService.Bookings"":** the CDS part is there but the JS handler isn't, or its name has a typo (`checkin` vs `checkIn`). Names are case-sensitive.
- **`405` Method Not Allowed:** you sent GET. Actions always need POST.
- **Forgetting `;` after `actions { … }`:** CDS compile error at the next line.
- **`req.data.ID` instead of `req.params[0]`:** `req.data` holds the action's **parameters** (none here). The booking's key is in the URL, so it's in `req.params`.
- **No `if (!booking)` check:** for an unknown ID, `booking.status` crashes with "Cannot read properties of undefined", and the server can stop.
- **The button is there but nothing happens / status doesn't change on screen:** the side effects block is missing. The action ran; refresh the page to see it.
- **`Action: 'checkIn'` without `HotelService.`:** the list button shows but is active even with no row selected. Always use the full name.
- **Expecting a `@readonly` PATCH to fail:** it doesn't. It answers `200` and silently drops the field. Always look at the returned value.

---

[← Topic 1: Why CRUD isn't enough: actions and functions](01-why-crud-is-not-enough.md) · [All topics](README.md) · Next: [Topic 3: cancel(reason), an action with a parameter and its own result](03-cancel-with-reason.md) →
