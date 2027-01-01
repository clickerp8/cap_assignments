# Class 6, Topic 3: cancel(reason), an action with a parameter and its own result

[← Topic 2: checkIn(), our first action](02-first-action-checkin.md) · [All topics](README.md) · Next: [Topic 4: checkOut(), an action that writes and returns the invoice](04-checkout-and-invoice.md) →

**New terms**
- **Parameter:** an input the caller sends to an action, such as the reason for cancelling.
- **`not null`:** on a parameter, it means "required". CAP rejects the call if it's missing or empty.
- **`req.data`:** inside an action, it holds the **parameters** from the request body.
- **Custom type:** a structure we define ourselves with `type … { }`. It isn't a table, just the shape of some data, here the result of `cancel`.

---

## 3.1 The story

On 2 January Rohan calls the hotel: *"My flight is cancelled, please cancel BK-2026-004."* He was due to arrive **tomorrow**, 3 January. The front desk must:
1. cancel only a booking that is still **Booked**,
2. write down **why**,
3. charge a **late cancellation fee** if it's too close to the check-in day,
4. tell Rohan **how much** he pays.

So this action needs an **input** (the reason) and gives back **its own answer** (the fee).

**Hotel Sagar's fee rule (sample rule for class):** cancel 2 or more days before check-in: free. Less than 2 days: one night's rate.

## 3.2 Step 1: two new fields to remember the cancel

In `db/schema.cds`, in `Bookings`, below `status`:

```cds
  cancelReason : String(200);
  cancelFee    : Decimal(10,2);
```

## 3.3 Step 2: the action, its parameter and its result type

In `srv/hotel-service.cds`, add `cancel` below `checkIn`, and a type below the `Bookings` entity:

```cds
  entity Bookings as projection on db.Bookings actions {
    // the guest has arrived: Booked -> Checked in
    action checkIn() returns Bookings;
    // the guest calls off the booking: Booked -> Cancelled
    action cancel(reason : String not null) returns CancelResult;
  };

  // what cancel() sends back
  type CancelResult {
    bookingNo : String;
    fee       : Decimal(10,2);
    message   : String;
  }
```

- `reason : String not null`: one required parameter. We write parameters like fields: `name : Type`.
- `returns CancelResult`: not a booking this time, but **our own answer**: booking number, fee and a message.

The new fields must also stay out of PATCH. Extend the `annotate` at the end:

```cds
annotate HotelService.Bookings with {
  status       @readonly;
  cancelReason @readonly;
  cancelFee    @readonly;
};
```

In `$metadata`:

```xml
<Action Name="cancel" IsBound="true">
  <Parameter Name="in" Type="HotelService.Bookings"/>
  <Parameter Name="reason" Type="Edm.String" Nullable="false"/>
  <ReturnType Type="HotelService.CancelResult"/>
</Action>
```

`Nullable="false"` is our `not null`.

## 3.4 Step 3: the handler

In `srv/hotel-service.js`, change the first line of `init()` so we also get `Rooms`:

```js
    const { Bookings, Rooms } = this.entities
```

Then add this above `return super.init()`:

```js
    // ACTION: cancel one booking, with a reason
    this.on('cancel', 'Bookings', async (req) => {
      const { ID } = req.params[0]
      const { reason } = req.data                        // the parameter from the body
      const booking = await SELECT.one.from(Bookings, ID)
      if (!booking) return req.reject(404, 'Booking not found')
      if (booking.status !== 'B') {
        return req.reject(409, `Booking ${booking.bookingNo} cannot be cancelled: status is ${booking.status}`)
      }

      // fee rule: less than 2 days before check-in = one night's rate
      const today = new Date().toISOString().slice(0, 10)          // '2026-12-30'
      const daysLeft = (new Date(booking.checkInDate) - new Date(today)) / 86400000
      let fee = 0
      if (daysLeft < 2) {
        const room = await SELECT.one.from(Rooms, booking.room_number).columns('type.rate as rate')
        fee = Number(room.rate)                          // "2500.00" -> 2500
      }

      await UPDATE(Bookings, ID).with({ status: 'C', cancelReason: reason, cancelFee: fee })
      const message = fee > 0 ? `Cancelled. Late cancellation fee: ${fee} INR` : 'Cancelled free of charge'
      req.info(message)                                  // Fiori shows it as a message
      return {
        bookingNo: booking.bookingNo,
        fee,
        message
      }
    })
```

What's new compared to `checkIn`:
- **Two places for input:** `req.params[0]` is **which** booking (from the URL). `req.data` is **what** the caller tells us (from the body).
- `86400000` is the number of milliseconds in one day, so `daysLeft` is a number of days.
- `'type.rate as rate'`: follow the room's association to its room type and read the rate, in one query.
- We return a **plain object** with the fields of `CancelResult`. CAP turns it into JSON.
- `req.info(message)`: an **information message** sent with the answer. Fiori shows it in a popup (3.7); `test.http` gets it in the `sap-messages` header.

## 3.5 Prove it

Save (fresh data) and add:

```http
### 18. Rohan cancels, 1 day before check-in (late)
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000004)/cancel
Content-Type: application/json

{ "reason": "Flight cancelled" }

### 19. Cancel it again
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000004)/cancel
Content-Type: application/json

{ "reason": "Flight cancelled" }

### 20. No reason
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000005)/cancel
Content-Type: application/json

{}

### 21. Wrong parameter name
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000005)/cancel
Content-Type: application/json

{ "text": "Changed plans" }

### 22. Vikram is already in the hotel
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000002)/cancel
Content-Type: application/json

{ "reason": "Changed plans" }

### 23. Ananya cancels BK-2026-007, 8 days before check-in (free)
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000007)/cancel
Content-Type: application/json

{ "reason": "Changed plans" }

### 24. What was saved?
GET {{svc}}/Bookings?$select=bookingNo,status,cancelReason,cancelFee&$filter=status eq 'C'
```

| Request | Result |
| --- | --- |
| 18. Rohan, 1 day early | `200` `{ "bookingNo": "BK-2026-004", "fee": 4000, "message": "Cancelled. Late cancellation fee: 4000 INR" }` (room 202 is Deluxe, 4000 a night) |
| 19. Again | `409` "… cannot be cancelled: status is C" |
| 20. No reason (also `""`) | `400` `ASSERT_MANDATORY` "Provide the missing value.", `target: reason` |
| 21. Wrong name | `400` "Property "text" does not exist in cancel" |
| 22. Checked in | `409` "… cannot be cancelled: status is I" |
| 23. Ananya, 8 days early | `200` `{ "bookingNo": "BK-2026-007", "fee": 0, "message": "Cancelled free of charge" }` |
| 24. Saved | 004: reason "Flight cancelled", fee 4000.00. 007: reason "Changed plans", fee 0.00. 008: from the sample data, reason and fee `null` |

> **The fee depends on the day you run it.** On 2 Jan, Rohan's check-in (3 Jan) is 1 day away: fee. Run before 1 Jan, it would be free. Ananya's 10 Jan stay is free until 8 Jan.

Requests 20 and 21 are checked by **CAP**, before our handler runs. We wrote no code for them: `not null` in CDS was enough.

## 3.6 Debug it: why did Rohan pay 4,000?

A **debugger** lets you stop the server in the middle of a handler and look at every value. Let's see where the 4,000 comes from.

1. In VS Code, open a new terminal with **+ ▾ → JavaScript Debug Terminal**. Stop the old `cds watch` and run `cds watch` **in this terminal**.
2. In `srv/hotel-service.js`, inside `cancel`, click to the left of the line number of `let fee = 0`. A **red dot** appears: a **breakpoint**, a place where the server will stop.
3. Send **request 18** (Rohan cancels). VS Code jumps to the red dot and the line is highlighted. The request waits.
4. Look at the values: hover over a name, or open **Variables** in the Run and Debug view:

| Name | Value | Meaning |
| --- | --- | --- |
| `req.params[0]` | `{ ID: 'b1000000-…-000000000004' }` | **which** booking: from the URL |
| `req.data` | `{ reason: 'Flight cancelled' }` | **what** the caller says: from the body |
| `booking.checkInDate` | `'2027-01-03'` | Rohan arrives tomorrow |
| `today` | `'2027-01-02'` | the class day |
| `daysLeft` | `1` | less than 2: late! |

5. Press **Step Over (F10)** a few times. You see the server go **into** `if (daysLeft < 2)`, read the room rate, and `fee` becomes `4000`.
6. In the **Debug Console**, type `daysLeft < 2` and press Enter: `true`. You can test any expression there.
7. Press **Continue (F5)**. The request finishes, and `test.http` shows the answer with the fee.

Remove the red dot (click it again) when you're done.

> The same works for **every** handler: `checkIn`, `checkOut`, all of them. When an action gives a result you don't expect, put a breakpoint at its first line and look.

## 3.7 The Cancel button in Fiori

In `srv/annotations.cds`:

**1. Show the new fields** in `UI.FieldGroup #Main`, after `{ Value: status }`:

```cds
    { Value: status },
    { Value: cancelReason },
    { Value: cancelFee }
  ]},
```

and give them titles:

```cds
annotate HotelService.Bookings with {
  cancelReason @title: 'Cancel Reason';
  cancelFee    @title: 'Cancel Fee (INR)';
};
```

**2. The button**, next to Check in, in `UI.LineItem` **and** `UI.Identification`:

```cds
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkIn', Label: 'Check in' },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.cancel',  Label: 'Cancel booking' }
```

**3. The popup field and the refresh:** extend the `annotate … with actions` block from Topic 2:

```cds
// the popup field, and refresh the booking after each action
annotate HotelService.Bookings with actions {
  @Common.SideEffects: { TargetProperties: ['in/status'] }
  checkIn;
  @Common.SideEffects: { TargetProperties: ['in/status', 'in/cancelReason', 'in/cancelFee'] }
  cancel ( reason @title: 'Reason' @UI.MultiLineText );
};
```

- **The popup comes for free:** the action has a parameter, so Fiori asks for it before calling. `@title` is its label, `@UI.MultiLineText` makes it a big text box.
- Press the popup's button with no reason: the field turns red with CAP's `not null` message, and nothing is cancelled.
- The side effects now list three fields, because `cancel` returns a `CancelResult`, not the booking.

**Try it:** open **BK-2026-005** (Sara), press **Cancel booking**. A popup asks for the **Reason** (`images/topic-03-cancel-popup.png`). Type "Flight cancelled" and press **Cancel booking**:
- an **Information** popup "Cancelled free of charge": that's our `req.info` (`images/topic-03-after-cancel.png`),
- Status `C`, Cancel Reason "Flight cancelled", Cancel Fee 0.00 on the page.

Press **Cancel booking** again: an **Error** popup "… cannot be cancelled: status is C", the same `409` as request 19.

## 3.8 Files at the end of this topic

**`db/schema.cds`** (only `Bookings` changed)
```cds
entity Bookings : cuid, managed {
  bookingNo    : String(20);        // filled by code: BK-2027-001, ...
  guest        : Association to Guests;
  room         : Association to Rooms;
  checkInDate  : Date @mandatory;
  checkOutDate : Date @mandatory;
  guests       : Integer default 1;
  status       : BookingStatus default 'B';
  cancelReason : String(200);
  cancelFee    : Decimal(10,2);
  invoices     : Association to many Invoices on invoices.booking = $self;
}
```

**`srv/hotel-service.cds`**
```cds
using { hotel as db } from '../db/schema';

service HotelService {
  entity Bookings as projection on db.Bookings actions {
    // the guest has arrived: Booked -> Checked in
    action checkIn() returns Bookings;
    // the guest calls off the booking: Booked -> Cancelled
    action cancel(reason : String not null) returns CancelResult;
  };

  // what cancel() sends back
  type CancelResult {
    bookingNo : String;
    fee       : Decimal(10,2);
    message   : String;
  }
  entity Invoices as projection on db.Invoices;
  @readonly entity RoomTypes as projection on db.RoomTypes;
  @readonly entity Rooms     as projection on db.Rooms;
  @readonly entity Guests    as projection on db.Guests;
}

// close the side door: status changes only through actions
annotate HotelService.Bookings with {
  status       @readonly;
  cancelReason @readonly;
  cancelFee    @readonly;
};
```

**`srv/hotel-service.js`**
```js
import cds from '@sap/cds'

export default class HotelService extends cds.ApplicationService {
  init() {
    const { Bookings, Rooms } = this.entities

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

    // ACTION: cancel one booking, with a reason
    this.on('cancel', 'Bookings', async (req) => {
      const { ID } = req.params[0]
      const { reason } = req.data                        // the parameter from the body
      const booking = await SELECT.one.from(Bookings, ID)
      if (!booking) return req.reject(404, 'Booking not found')
      if (booking.status !== 'B') {
        return req.reject(409, `Booking ${booking.bookingNo} cannot be cancelled: status is ${booking.status}`)
      }

      // fee rule: less than 2 days before check-in = one night's rate
      const today = new Date().toISOString().slice(0, 10)          // '2026-12-30'
      const daysLeft = (new Date(booking.checkInDate) - new Date(today)) / 86400000
      let fee = 0
      if (daysLeft < 2) {
        const room = await SELECT.one.from(Rooms, booking.room_number).columns('type.rate as rate')
        fee = Number(room.rate)                          // "2500.00" -> 2500
      }

      await UPDATE(Bookings, ID).with({ status: 'C', cancelReason: reason, cancelFee: fee })
      const message = fee > 0 ? `Cancelled. Late cancellation fee: ${fee} INR` : 'Cancelled free of charge'
      req.info(message)                                  // Fiori shows it as a message
      return {
        bookingNo: booking.bookingNo,
        fee,
        message
      }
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
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkIn', Label: 'Check in' },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.cancel',  Label: 'Cancel booking' }
  ],
  UI.FieldGroup #Main: { Data: [
    { Value: guest_ID, Label: 'Guest' },
    { Value: room_number, Label: 'Room' },
    { Value: checkInDate },
    { Value: checkOutDate },
    { Value: guests },
    { Value: status },
    { Value: cancelReason },
    { Value: cancelFee }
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
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkIn', Label: 'Check in' },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.cancel',  Label: 'Cancel booking' }
  ]
);

annotate HotelService.Bookings with {
  cancelReason @title: 'Cancel Reason';
  cancelFee    @title: 'Cancel Fee (INR)';
};

// the popup field, and refresh the booking after each action
annotate HotelService.Bookings with actions {
  @Common.SideEffects: { TargetProperties: ['in/status'] }
  checkIn;
  @Common.SideEffects: { TargetProperties: ['in/status', 'in/cancelReason', 'in/cancelFee'] }
  cancel ( reason @title: 'Reason' @UI.MultiLineText );
};
```

---

**Common mistakes**
- **The debugger doesn't stop:** `cds watch` runs in a normal terminal. It must run in the **JavaScript Debug Terminal**.
- **Reading the reason from `req.params`:** `req.params` has only the key from the URL. Parameters from the body are in `req.data`.
- **Sending the reason in the URL** (`…/cancel(reason='x')`): that's how **functions** take input. CAP ignores it for an action and answers `ASSERT_MANDATORY`. Actions take input in the JSON body.
- **`ASSERT_MANDATORY` with a reason in the body:** check the spelling. `{ "Reason": … }` is a different name, so you get "does not exist in cancel".
- **Forgetting `Rooms` in `const { Bookings, Rooms } = this.entities`:** "Rooms is not defined".
- **Returning fields that aren't in `CancelResult`:** the extra field is not in `$metadata`, so don't rely on it. Keep the returned object and the type the same.
- **The popup shows `reason` instead of `Reason`:** the `@title` must be inside the brackets: `cancel ( reason @title: 'Reason' )`.
- **Forgetting `@readonly` on the new fields:** then anyone can PATCH a fee of 0 on a late cancel.

---

[← Topic 2: checkIn(), our first action](02-first-action-checkin.md) · [All topics](README.md) · Next: [Topic 4: checkOut(), an action that writes and returns the invoice](04-checkout-and-invoice.md) →
