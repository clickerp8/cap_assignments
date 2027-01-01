# Class 6, Topic 7: quote(from, to), a bound function that calculates

[← Topic 6: availableRooms(from, to), an unbound function with a parameterized query](06-function-available-rooms.md) · [All topics](README.md) · Next: [Topic 8: GET vs POST, why reads and writes are kept apart](08-get-vs-post.md) →

**New terms**
- **Bound function:** a read-only question about **one record**. Its URL starts with that record: `/RoomTypes('DLX')/quote(…)`.
- **Quote:** a price offer before booking. Nothing is saved.
- **Calculated field:** a field whose value CAP works out from other fields of the same record, for example `total = amount + tax`.

---

## 7.1 The story

The guest from Topic 6 hears "Deluxe is free from 3 to 5 January" and asks: *"How much would that be?"* The front desk needs a price for **this room type** and **these dates**, without booking anything.

- It only calculates, it saves nothing: a **function**.
- It's about **one** room type: **bound** to `RoomTypes`.

Hotel Sagar's price rules (sample rules for class): nights × rate, **10% off for 5 nights or more**, then **12% tax**.

## 7.2 Step 1: the function on RoomTypes

In `srv/hotel-service.cds`, give `RoomTypes` an `actions { }` block. Yes, functions also go in the block called `actions`:

```cds
  @readonly entity RoomTypes as projection on db.RoomTypes actions {
    // what would a stay in this room type cost? (only calculates)
    function quote(from : Date not null, to : Date not null) returns Quote;
  };
```

And the result type, next to `CancelResult`:

```cds
  // what quote() sends back
  type Quote {
    roomType   : String;
    nights     : Integer;
    rate       : Decimal(10,2);
    roomAmount : Decimal(10,2);
    discount   : Decimal(10,2);
    tax        : Decimal(10,2);
    total      : Decimal(10,2);
  }
```

> `RoomTypes` is `@readonly`: nobody can change room types. A **function** on it is still fine, because a function only reads.

In `$metadata`: `<Function Name="quote" IsBound="true" …>` with the hidden first parameter `in` (the room type), then `from` and `to`.

## 7.3 Step 2: the handler

First line of `init()`:

```js
    const { Bookings, Rooms, Invoices, RoomTypes } = this.entities
```

Then, above `return super.init()`:

```js
    // BOUND FUNCTION: price of a stay in one room type (sample rules: 5+ nights 10% off, 12% tax)
    this.on('quote', 'RoomTypes', async (req) => {
      const { code } = req.params[0]                     // the room type in the URL, e.g. 'DLX'
      const { from, to } = req.data                      // the dates from the URL
      const type = await SELECT.one.from(RoomTypes, code)
      if (!type) return req.reject(404, 'Room type not found')
      const nights = (new Date(to) - new Date(from)) / 86400000
      if (nights < 1) return req.reject(400, 'to must be after from')

      const rate = Number(type.rate)
      const roomAmount = nights * rate
      const discount = nights >= 5 ? Math.round(roomAmount * 0.10 * 100) / 100 : 0
      const tax = Math.round((roomAmount - discount) * 0.12 * 100) / 100
      return {
        roomType: type.name, nights, rate, roomAmount, discount, tax,
        total: roomAmount - discount + tax
      }
    })
```

The same two places for input as in `cancel`:
- `req.params[0]`: **which** room type. The key of `RoomTypes` is `code`, so we get `{ code: 'DLX' }`.
- `req.data`: the **parameters** `from` and `to`, here from the URL.

Then plain calculation, and we **return** the result. No `INSERT`, no `UPDATE`.

## 7.4 Prove it with test.http

```http
### 39. Deluxe, 3 to 5 January (2 nights)
GET {{svc}}/RoomTypes('DLX')/quote(from=2027-01-03,to=2027-01-05)

### 40. Standard, 3 to 8 January (5 nights: discount)
GET {{svc}}/RoomTypes('STD')/quote(from=2027-01-03,to=2027-01-08)

### 41. A room type that doesn't exist
GET {{svc}}/RoomTypes('XXX')/quote(from=2027-01-03,to=2027-01-05)

### 42. Zero nights
GET {{svc}}/RoomTypes('DLX')/quote(from=2027-01-03,to=2027-01-03)

### 43. No room type in the URL
GET {{svc}}/RoomTypes/quote(from=2027-01-03,to=2027-01-05)
```

| Request | Result |
| --- | --- |
| 39. Deluxe, 2 nights | `200` `{ "roomType": "Deluxe", "nights": 2, "rate": 4000, "roomAmount": 8000, "discount": 0, "tax": 960, "total": 8960 }` |
| 40. Standard, 5 nights | `200` `roomAmount 12500, discount 1250, tax 1350, total 12600` |
| 41. XXX | `404` "Room type not found" |
| 42. Zero nights | `400` "to must be after from" |
| 43. No key | `400` "Function "quote" must be called on a single instance of HotelService.RoomTypes": a **bound** function needs its record |
| `POST` | `405`: functions are GET |

> Request 39 gives **8,960**, the same as Ananya's invoice INV-2026-001: 2 nights Deluxe. The rules match.

## 7.5 Why not a calculated field?

CAP can calculate fields, for example `total = roomAmount + tax` on an invoice. So why a function here?

A calculated field can only use **values stored in the same record**. A quote needs values **the caller chooses**: the dates, and so the number of nights. Those aren't in any table. **Inputs from the caller → a function with parameters.**

## 7.6 And in Fiori?

No button here either. Our Fiori app shows **bookings**, not room types, and a function's result has no place on the booking page. Like `availableRooms`, `quote` is made for a booking website or app that asks *"what would it cost?"* before the guest books.

## 7.7 All four kinds, built

| | Bound (one record) | Unbound (whole service) |
| --- | --- | --- |
| **Action** | `checkIn`, `cancel`, `checkOut` (Topics 2 to 4) | `markNoShows` (Topic 5) |
| **Function** | `quote` (this topic) | `availableRooms` (Topic 6) |

## 7.8 Files at the end of this topic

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

  // which rooms are free for these dates? (only reads)
  function availableRooms(from : Date not null, to : Date not null, guests : Integer) returns many AvailableRoom;

  type AvailableRoom {
    number    : String;
    floor     : Integer;
    typeName  : String;
    rate      : Decimal(10,2);
    maxGuests : Integer;
  }

  // what quote() sends back
  type Quote {
    roomType   : String;
    nights     : Integer;
    rate       : Decimal(10,2);
    roomAmount : Decimal(10,2);
    discount   : Decimal(10,2);
    tax        : Decimal(10,2);
    total      : Decimal(10,2);
  }

  // what cancel() sends back
  type CancelResult {
    bookingNo : String;
    fee       : Decimal(10,2);
    message   : String;
  }
  entity Invoices as projection on db.Invoices;
  @readonly entity RoomTypes as projection on db.RoomTypes actions {
    // what would a stay in this room type cost? (only calculates)
    function quote(from : Date not null, to : Date not null) returns Quote;
  };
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
    const { Bookings, Rooms, Invoices, RoomTypes } = this.entities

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

    // UNBOUND FUNCTION: free rooms between two dates
    this.on('availableRooms', async (req) => {
      const { from, to, guests } = req.data              // parameters from the URL
      if (to <= from) return req.reject(400, 'to must be after from')

      // rooms that are taken: an active booking overlaps the dates
      const taken = await SELECT.from(Bookings).columns('room_number')
        .where({ status: { in: ['B', 'I'] }, checkInDate: { '<': to }, checkOutDate: { '>': from } })
      const takenNumbers = taken.map(b => b.room_number)

      // all other rooms, with their type
      const rooms = await SELECT.from(Rooms)
        .columns('number', 'floor', 'type.name as typeName', 'type.rate as rate', 'type.maxGuests as maxGuests')
        .orderBy('number')
      return rooms.filter(r => !takenNumbers.includes(r.number) && (!guests || r.maxGuests >= guests))
    })

    // BOUND FUNCTION: price of a stay in one room type (sample rules: 5+ nights 10% off, 12% tax)
    this.on('quote', 'RoomTypes', async (req) => {
      const { code } = req.params[0]                     // the room type in the URL, e.g. 'DLX'
      const { from, to } = req.data                      // the dates from the URL
      const type = await SELECT.one.from(RoomTypes, code)
      if (!type) return req.reject(404, 'Room type not found')
      const nights = (new Date(to) - new Date(from)) / 86400000
      if (nights < 1) return req.reject(400, 'to must be after from')

      const rate = Number(type.rate)
      const roomAmount = nights * rate
      const discount = nights >= 5 ? Math.round(roomAmount * 0.10 * 100) / 100 : 0
      const tax = Math.round((roomAmount - discount) * 0.12 * 100) / 100
      return {
        roomType: type.name, nights, rate, roomAmount, discount, tax,
        total: roomAmount - discount + tax
      }
    })

    return super.init()
  }
}
```

---

**Common mistakes**
- **`/RoomTypes/quote(…)` without a key:** `400` "must be called on a single instance". A bound function needs `RoomTypes('DLX')`.
- **`RoomTypes(DLX)` without quotes:** CAP 10.2.3 accepts it, but by the OData rules a **string** key needs quotes: `RoomTypes('DLX')`. Write the quotes. (Bookings have a UUID key, which is written without quotes.)
- **`const { ID } = req.params[0]`:** the key of `RoomTypes` is `code`, not `ID`. Use the key name of the entity.
- **Forgetting `Number(type.rate)`:** the rate comes back as text "4000.00". `*` happens to convert it, but `+` would glue text together. Convert first.
- **`function quote` directly in the service, outside `RoomTypes … actions { }`:** then it's an **unbound** function, and `/RoomTypes('DLX')/quote(…)` doesn't exist.

> **Homework idea:** `checkOut` (Topic 4) doesn't give the 5-night discount, so Vikram's 5 nights cost 14,000 at check-out but 12,600 in a quote. Move the price rules into **one** helper used by both.

---

[← Topic 6: availableRooms(from, to), an unbound function with a parameterized query](06-function-available-rooms.md) · [All topics](README.md) · Next: [Topic 8: GET vs POST, why reads and writes are kept apart](08-get-vs-post.md) →
