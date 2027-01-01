# Class 6, Topic 5: markNoShows(), an unbound action

[← Topic 4: checkOut(), an action that writes and returns the invoice](04-checkout-and-invoice.md) · [All topics](README.md) · Next: [Topic 6: availableRooms(from, to), an unbound function with a parameterized query](06-function-available-rooms.md) →

**New terms**
- **Unbound action:** an action that belongs to the **whole service**, not to one record. Its URL has no key: `/markNoShows`.
- **No-show:** a guest with a booking who never arrives.
- **Night audit:** the hotel's end-of-day check, done once for **all** bookings.
- **`returns many`:** the action sends back a **list**, not one record.

---

## 5.1 The story

Every night the hotel does its **night audit**. One job: find every booking that is still **Booked** although its check-in day has **passed**, and mark it **No-show**, so the room is free to sell again.

Ask the bound-or-unbound question from Topic 1: *is it about one booking?* **No**, it's about all of them, and we don't even know which ones before we look. So it's an **unbound** action.

| | Bound (Topics 2 to 4) | Unbound (now) |
| --- | --- | --- |
| Belongs to | one booking | the whole service |
| Where in CDS | inside `entity Bookings … actions { }` | directly in the `service { }` |
| URL | `POST /Bookings(…)/checkIn` | `POST /markNoShows` |
| Handler | `this.on('checkIn', 'Bookings', …)` | `this.on('markNoShows', …)` (no entity) |
| `req.params[0]` | the booking | nothing: there is no record |

## 5.2 Step 1: the action

In `srv/hotel-service.cds`, **inside the service but outside any entity**, for example above `type CancelResult`:

```cds
  // night audit: every Booked booking whose check-in day has passed -> No-show
  action markNoShows() returns many Bookings;
```

In `$metadata`:

```xml
<Action Name="markNoShows" IsBound="false">
  <ReturnType Type="Collection(HotelService.Bookings)"/>
</Action>
<ActionImport Name="markNoShows" Action="HotelService.markNoShows" EntitySet="Bookings"/>
```

`IsBound="false"`, no `in` parameter, and the return type is a **Collection**: that's `returns many`.

## 5.3 Step 2: the handler

Above `return super.init()`:

```js
    // UNBOUND ACTION: night audit, mark all missed arrivals as No-show
    this.on('markNoShows', async (req) => {
      const today = new Date().toISOString().slice(0, 10)
      const missed = await SELECT.from(Bookings).columns('ID', 'bookingNo')
        .where({ status: 'B', checkInDate: { '<': today } })
      if (missed.length === 0) {
        req.info('No missed arrivals')
        return []
      }
      const ids = missed.map(b => b.ID)
      await UPDATE(Bookings).set({ status: 'N' }).where({ ID: { in: ids } })
      req.info(`${missed.length} bookings marked as No-show: ${missed.map(b => b.bookingNo).join(', ')}`)
      return SELECT.from(Bookings).where({ ID: { in: ids } })
    })
```

- `this.on('markNoShows', …)`: **no** `'Bookings'`, because it isn't bound to an entity.
- `{ '<': today }`: check-in day **before** today.
- `missed.map(b => b.ID)`: turns the list of bookings into a list of IDs.
- `UPDATE(Bookings).set(…).where({ ID: { in: ids } })`: **one** UPDATE for all of them.
- We return the changed bookings (`returns many`), or an empty list `[]`.

## 5.4 Prove it with test.http

```http
### 30. Night audit
POST {{svc}}/markNoShows
Content-Type: application/json

{}

### 31. Run it again
POST {{svc}}/markNoShows
Content-Type: application/json

{}

### 32. Who is a no-show?
GET {{svc}}/Bookings?$select=bookingNo,status,checkInDate&$filter=status eq 'N'
```

| Request | Result (same on 30 Dec 2026 and 2 Jan 2027) |
| --- | --- |
| 30. Night audit | `200`, a list with BK-2026-009 and BK-2026-010, `"status": "N"`. Header `sap-messages`: "2 bookings marked as No-show: BK-2026-009, BK-2026-010" |
| 31. Again | `200`, `"value": []`, message "No missed arrivals" |
| 32. No-shows | BK-2026-009 (27 Dec) and BK-2026-010 (29 Dec) |
| `GET /markNoShows` | `405`: an action is always POST |

> **The result depends on the day.** It marks bookings whose check-in day is **before today**. On 2 Jan it finds 009 and 010. On 4 Jan it would also catch BK-2026-004 (3 Jan), unless it was checked in or cancelled.

Request 31 shows something nice: running the night audit twice does no harm. The second run finds nothing to do. We'll come back to this "safe to repeat" idea in Topic 8.

> This is a **mass operation**, like "close the posting period" from the Topic 1 table: one call, many records.

## 5.5 The Mark no-shows button in Fiori

An unbound action has no record, so its button belongs **above the list**, not on the object page. In `srv/annotations.cds`, add to `UI.LineItem` after Check out:

```cds
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.EntityContainer/markNoShows', Label: 'Mark no-shows' }
```

- `HotelService.EntityContainer/markNoShows`: the name for an **unbound** action in Fiori. (Bound ones were just `HotelService.checkIn`.)

And refresh the whole list afterwards. At the end of the file:

```cds
// unbound action: refresh the whole Bookings list afterwards
annotate HotelService.markNoShows with @(
  Common.SideEffects: { TargetEntities: ['/HotelService.EntityContainer/Bookings'] }
);
```

- There's no `in` here (no record), so the target is the **whole entity set**, written with a leading `/`.
- The annotation is on the **action itself**, not inside `annotate Bookings with actions`.

**Try it:** open the list. **Mark no-shows** is active **without selecting a row**, while Check in, Cancel booking and Check out stay grey until you select one (`images/topic-05-list-button.png`). Press it:
- an **Information** popup "2 bookings marked as No-show: BK-2026-009, BK-2026-010" (`images/topic-05-after-noshows.png`),
- press **OK**: the list shows `N` for 009 and 010 (`images/topic-05-list-refreshed.png`).

Without the side effects, the list still shows `B` until you press **Go**.

## 5.6 Files at the end of this topic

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

  // night audit: every Booked booking whose check-in day has passed -> No-show
  action markNoShows() returns many Bookings;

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

    // UNBOUND ACTION: night audit, mark all missed arrivals as No-show
    this.on('markNoShows', async (req) => {
      const today = new Date().toISOString().slice(0, 10)
      const missed = await SELECT.from(Bookings).columns('ID', 'bookingNo')
        .where({ status: 'B', checkInDate: { '<': today } })
      if (missed.length === 0) {
        req.info('No missed arrivals')
        return []
      }
      const ids = missed.map(b => b.ID)
      await UPDATE(Bookings).set({ status: 'N' }).where({ ID: { in: ids } })
      req.info(`${missed.length} bookings marked as No-show: ${missed.map(b => b.bookingNo).join(', ')}`)
      return SELECT.from(Bookings).where({ ID: { in: ids } })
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
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkOut', Label: 'Check out' },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.EntityContainer/markNoShows', Label: 'Mark no-shows' }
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

// unbound action: refresh the whole Bookings list afterwards
annotate HotelService.markNoShows with @(
  Common.SideEffects: { TargetEntities: ['/HotelService.EntityContainer/Bookings'] }
);
```

---

**Common mistakes**
- **`this.on('markNoShows', 'Bookings', …)`:** that's for a bound action. For an unbound one, CAP can't find a handler: `501` "has no handler".
- **Putting `markNoShows` inside `entity Bookings … actions { }`:** then it's bound, and the URL needs a booking: `/Bookings(…)/markNoShows`.
- **Calling `/Bookings/markNoShows`:** `405` "Method POST is not allowed for singletons and individual entities". An unbound action is called right after the service path: `{{svc}}/markNoShows`.
- **`Action: 'HotelService.markNoShows'` in Fiori:** that's the bound style. For unbound actions use `HotelService.EntityContainer/markNoShows`.
- **Comparing dates as `new Date()` objects in `where`:** CAP stores `Date` as text `'2026-12-30'`, so compare with the same text format, as with `today` here.

---

[← Topic 4: checkOut(), an action that writes and returns the invoice](04-checkout-and-invoice.md) · [All topics](README.md) · Next: [Topic 6: availableRooms(from, to), an unbound function with a parameterized query](06-function-available-rooms.md) →
