# Class 6, Topic 4: checkOut(), an action that writes and returns the invoice

[← Topic 3: cancel(reason), an action with a parameter and its own result](03-cancel-with-reason.md) · [All topics](README.md) · Next: [Topic 5: markNoShows(), an unbound action](05-unbound-action-no-shows.md) →

**New terms**
- **Helper function:** a small piece of code with a name that other code calls, here `generateInvoice()`.
- **`INSERT.into(...).entries(...)`:** CAP's way to add a new record from code.
- **`cds.utils.uuid()`:** makes a new unique ID, like the ones CAP gives to `cuid` entities.

---

## 4.1 The story

Vikram Singh (BK-2026-002, room 101 Standard, 28 Dec to 2 Jan) is leaving **today**, 2 January. The front desk presses **Check out**. Three things must happen together:
1. only a **Checked in** booking can be checked out,
2. the **invoice** is written: nights × rate, plus 12% tax (sample rule),
3. Vikram **sees the bill** right away.

## 4.2 Step 1: the action

In `srv/hotel-service.cds`, below `cancel`:

```cds
    // the guest leaves: Checked in -> Checked out, and write the invoice
    action checkOut() returns Invoices;
```

`returns Invoices`: this action doesn't return the booking, it returns **the new invoice**. An action may return any entity, a type of our own (like `CancelResult`), or nothing.

## 4.3 Step 2: the invoice helper

In `srv/hotel-service.js`, first line of `init()`:

```js
    const { Bookings, Rooms, Invoices } = this.entities
```

Then, above `return super.init()`, the helper:

```js
    // HELPER: write the invoice for one booking (12% tax is a sample rule)
    const generateInvoice = async (booking) => {
      const nights = (new Date(booking.checkOutDate) - new Date(booking.checkInDate)) / 86400000
      const room = await SELECT.one.from(Rooms, booking.room_number).columns('type.rate as rate')
      const roomAmount = nights * Number(room.rate)
      const tax = Math.round(roomAmount * 0.12 * 100) / 100
      const year = new Date().getFullYear()
      const last = await SELECT.one.from(Invoices).columns('invoiceNo')
        .where({ invoiceNo: { like: `INV-${year}-%` } }).orderBy('invoiceNo desc')
      const lastNumber = last ? Number(last.invoiceNo.slice(-3)) : 0
      const invoice = {
        ID: cds.utils.uuid(),
        invoiceNo: `INV-${year}-${String(lastNumber + 1).padStart(3, '0')}`,
        booking_ID: booking.ID,
        nights, roomAmount, tax,
        total: roomAmount + tax
      }
      await INSERT.into(Invoices).entries(invoice)
      return invoice
    }
```

- **Nights:** check-out date minus check-in date, in days. Vikram: 28 Dec to 2 Jan = 5.
- **Rate:** the same `'type.rate as rate'` query as in `cancel`.
- **Tax:** 12%, rounded to paise (`* 100`, round, `/ 100`).
- **Invoice number:** the same idea as the booking number: last number + 1.
- `booking_ID`: links the invoice to the booking. That's why it shows up under **Invoices** on the booking's page.

## 4.4 Step 3: the action handler

Below the helper:

```js
    // ACTION: check out one booking and return its invoice
    this.on('checkOut', 'Bookings', async (req) => {
      const { ID } = req.params[0]
      const booking = await SELECT.one.from(Bookings, ID)
      if (!booking) return req.reject(404, 'Booking not found')
      if (booking.status !== 'I') {
        return req.reject(409, `Booking ${booking.bookingNo} cannot be checked out: status is ${booking.status}`)
      }
      const invoice = await generateInvoice(booking)
      await UPDATE(Bookings, ID).with({ status: 'O' })
      req.info(`Invoice ${invoice.invoiceNo}: total ${invoice.total} INR`)
      return SELECT.one.from(Invoices, invoice.ID)        // the new invoice, as saved
    })
```

The handler reads like the front desk: **check the rule, write the bill, change the status, show the bill.**

## 4.5 Prove it with test.http

```http
### 25. Vikram checks out
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000002)/checkOut
Content-Type: application/json

{}

### 26. Check out Vikram again
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000002)/checkOut
Content-Type: application/json

{}

### 27. Meera checks out (Suite)
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000003)/checkOut
Content-Type: application/json

{}

### 28. Rohan hasn't arrived yet
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000004)/checkOut
Content-Type: application/json

{}

### 29. Vikram's booking with its invoice
GET {{svc}}/Bookings(b1000000-0000-4000-8000-000000000002)?$select=status&$expand=invoices($select=invoiceNo,total)
```

| Request | Result |
| --- | --- |
| 25. Vikram | `200`, the invoice: `INV-2027-001`, 5 nights, 12500.00 + 1500.00 = **14000.00** |
| 26. Again | `409` "Booking BK-2026-002 cannot be checked out: status is O" |
| 27. Meera | `200`, `INV-2027-002`, 2 nights × 8000 = 16000.00 + 1920.00 = **17920.00** |
| 28. Rohan (B) | `409` "… cannot be checked out: status is B" |
| 29. Booking | `"status": "O"`, `invoices: [ INV-2027-001, 14000.00 ]` |

In `test.http`, the `sap-messages` header of 25 says "Invoice INV-2027-001: total 14000 INR".

> The number uses the current year, like the booking number. The sample invoice is from 2026, so the first one in 2027 is `INV-2027-001`.

## 4.6 The Check out button in Fiori

In `srv/annotations.cds`, add the button in `UI.LineItem` **and** `UI.Identification`, after Cancel booking:

```cds
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.cancel',  Label: 'Cancel booking' },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkOut', Label: 'Check out' }
```

And the side effects, in the `annotate … with actions { }` block:

```cds
  @Common.SideEffects: { TargetProperties: ['in/status'], TargetEntities: ['in/invoices'] }
  checkOut;
```

`TargetEntities: ['in/invoices']`: "read the **Invoices list** of this booking again", so the new invoice appears at once. (Side effects = after this button, refresh these fields or lists.)

**Try it:** open **BK-2026-002** (Vikram), press **Check out**:
- an **Information** popup "Invoice INV-2027-001: total 14000 INR" (the screenshot `images/topic-04-after-checkout.png` was taken in 2026 and shows INV-2026-002),
- Status `O`, and **Invoices (1)** with INV-2027-001: 5 nights, 12,500.00, 1,500.00, 14,000.00 (`images/topic-04-invoice-list.png`).

Press **Check out** again: Error popup, "status is O".

## 4.7 All or nothing

`checkOut` does two writes: `INSERT` the invoice, then `UPDATE` the status. What if the second one fails?

CAP runs each request in **one transaction**: all its changes are saved together at the end, or **none** of them. If anything fails after the `INSERT`, the invoice is thrown away too. There is never a bill without a check-out, or a check-out without a bill.

That's reason 4 from Topic 1, **transactional atomicity**, and we got it without writing any code.

## 4.8 Files at the end of this topic

**`srv/hotel-service.cds`**
```cds
using { hotel as db } from '../db/schema';

service HotelService {
  entity Bookings as projection on db.Bookings actions {
    // the guest has arrived: Booked -> Checked in
    action checkIn() returns Bookings;
    // the guest calls off the booking: Booked -> Cancelled
    action cancel(reason : String not null) returns CancelResult;
    // the guest leaves: Checked in -> Checked out, and write the invoice
    action checkOut() returns Invoices;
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
    const { Bookings, Rooms, Invoices } = this.entities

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

    // HELPER: write the invoice for one booking (12% tax is a sample rule)
    const generateInvoice = async (booking) => {
      const nights = (new Date(booking.checkOutDate) - new Date(booking.checkInDate)) / 86400000
      const room = await SELECT.one.from(Rooms, booking.room_number).columns('type.rate as rate')
      const roomAmount = nights * Number(room.rate)
      const tax = Math.round(roomAmount * 0.12 * 100) / 100
      const year = new Date().getFullYear()
      const last = await SELECT.one.from(Invoices).columns('invoiceNo')
        .where({ invoiceNo: { like: `INV-${year}-%` } }).orderBy('invoiceNo desc')
      const lastNumber = last ? Number(last.invoiceNo.slice(-3)) : 0
      const invoice = {
        ID: cds.utils.uuid(),
        invoiceNo: `INV-${year}-${String(lastNumber + 1).padStart(3, '0')}`,
        booking_ID: booking.ID,
        nights, roomAmount, tax,
        total: roomAmount + tax
      }
      await INSERT.into(Invoices).entries(invoice)
      return invoice
    }

    // ACTION: check out one booking and return its invoice
    this.on('checkOut', 'Bookings', async (req) => {
      const { ID } = req.params[0]
      const booking = await SELECT.one.from(Bookings, ID)
      if (!booking) return req.reject(404, 'Booking not found')
      if (booking.status !== 'I') {
        return req.reject(409, `Booking ${booking.bookingNo} cannot be checked out: status is ${booking.status}`)
      }
      const invoice = await generateInvoice(booking)
      await UPDATE(Bookings, ID).with({ status: 'O' })
      req.info(`Invoice ${invoice.invoiceNo}: total ${invoice.total} INR`)
      return SELECT.one.from(Invoices, invoice.ID)        // the new invoice, as saved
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
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.cancel',  Label: 'Cancel booking' },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkOut', Label: 'Check out' }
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
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.cancel',  Label: 'Cancel booking' },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkOut', Label: 'Check out' }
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
  @Common.SideEffects: { TargetProperties: ['in/status'], TargetEntities: ['in/invoices'] }
  checkOut;
};
```

## If someone asks: "Why not just call `generateInvoice()` from an event handler?"

A good question, because it would work. Before we had actions, it would look like this (a sketch, **don't type it**):

```js
// the event-handler way: watch every UPDATE and react to status 'O'
this.after('UPDATE', 'Bookings', async (result, req) => {
  if (req.data.status !== 'O') return              // was it a check-out? guess from the field
  const booking = await SELECT.one.from(Bookings, req.data.ID)
  await generateInvoice(booking)                   // the same helper
})
// the client:  PATCH /Bookings(…002)  { "status": "O" }
```

The bill would be written. But compare:

| | `after UPDATE` + PATCH | `checkOut()` action |
| --- | --- | --- |
| When does the code run? | on **every** update of a booking, then guesses "did status become O?" | **only** when someone checks out |
| Rule "only Checked in" | needs the old status, so an extra `before` handler | one `if` at the top |
| The guest sees the bill | no, PATCH answers with the booking; a second request is needed | yes, the action **returns the invoice** |
| Inputs (payment method, minibar) | no place for them | add parameters: `checkOut(payment : String)` |
| Status field | must stay editable | `@readonly`, only actions change it |
| Fiori | the user types `O` into Status | a **Check out** button |

> **The point:** the invoice code is the **same** `generateInvoice()` in both. What changes is **when** and **by whom** it's started. An event handler reacts to *"some field changed"*. An action is started on purpose: *"check out this guest"*.

---

**Common mistakes**
- **"Invoices is not defined":** add `Invoices` to `const { Bookings, Rooms, Invoices } = this.entities`.
- **The invoice appears only after a refresh:** `TargetEntities: ['in/invoices']` is missing in the side effects.
- **The invoice is written but the status stays `I`:** an error after `INSERT` (for example a typo in `UPDATE`). CAP runs the whole action in one **transaction**, so after a failure nothing is saved, not even the invoice. Check the terminal for the error.
- **Helper below the handler that uses it:** it still works, but put helpers first: it's easier to read.

---

[← Topic 3: cancel(reason), an action with a parameter and its own result](03-cancel-with-reason.md) · [All topics](README.md) · Next: [Topic 5: markNoShows(), an unbound action](05-unbound-action-no-shows.md) →
