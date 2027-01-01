# Class 6, Topic 6: availableRooms(from, to), an unbound function with a parameterized query

[← Topic 5: markNoShows(), an unbound action](05-unbound-action-no-shows.md) · [All topics](README.md) · Next: [Topic 7: quote(from, to), a bound function that calculates](07-bound-function-quote.md) →

**New terms**
- **Function:** a named **question** to the service. It only reads, never changes data, and is called with **GET**.
- **Parameterized query:** a database query whose values come from the caller, here the two dates.
- **Optional parameter:** a parameter without `not null`. The caller may leave it out.
- **Overlap:** two date ranges share at least one night.

---

## 6.1 The story

A guest calls: *"Do you have a room from 3 to 5 January?"* The front desk must find every room that has **no active booking** on those nights. It changes nothing, it only **asks**. So it's a **function**, not an action.

Is it about one record? **No**, it's about all rooms. So it's an **unbound** function.

## 6.2 When are two stays "overlapping"?

A room is **taken** for our dates if an active booking (Booked or Checked in) starts **before our check-out** and ends **after our check-in**:

```
             our stay:        from ├──────────┤ to
  taken:        ├────────┤                                  ends after from, starts before to
  taken:                          ├──────┤                  inside
  taken:                                 ├────────────┤     starts before to
  free:   ├────┤                                            ends before (or on) from
  free:                                     to ├──────┤     starts on (or after) to
```

As a rule: `checkInDate < to` **and** `checkOutDate > from`. A guest who leaves on the 3rd frees the room for a guest arriving on the 3rd.

## 6.3 Step 1: the function

In `srv/hotel-service.cds`, inside the service, next to `markNoShows`:

```cds
  // which rooms are free for these dates? (only reads)
  function availableRooms(from : Date not null, to : Date not null, guests : Integer) returns many AvailableRoom;

  type AvailableRoom {
    number    : String;
    floor     : Integer;
    typeName  : String;
    rate      : Decimal(10,2);
    maxGuests : Integer;
  }
```

- `function` instead of `action`: that's the only keyword change.
- Two **required** dates, one **optional** `guests`.
- `returns many AvailableRoom`: a list, in our own shape: room plus type name and rate, so the front desk can quote a price.

In `$metadata`:

```xml
<Function Name="availableRooms" IsBound="false" IsComposable="false">
  <Parameter Name="from" Type="Edm.Date" Nullable="false"/>
  <Parameter Name="to" Type="Edm.Date" Nullable="false"/>
  <Parameter Name="guests" Type="Edm.Int32"/>
  <ReturnType Type="Collection(HotelService.AvailableRoom)" Nullable="true"/>
</Function>
```

## 6.4 Step 2: the handler

Above `return super.init()`:

```js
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
```

- `req.data`: for a function, the parameters come from the **URL**, but we read them the same way as for an action.
- **The parameterized query:** `from` and `to` from the caller go straight into `.where(...)`. CAP passes them to the database safely as values, so nobody can inject SQL through the URL.
- `status: { in: ['B', 'I'] }`: cancelled, no-show and checked-out bookings don't block a room.
- `!guests || …`: if `guests` wasn't sent, every room fits.
- No `UPDATE`, no `INSERT`: a function only reads.

## 6.5 Prove it with test.http

```http
### 33. Free rooms 3 to 5 January
GET {{svc}}/availableRooms(from=2027-01-03,to=2027-01-05)

### 34. The same, for 3 guests
GET {{svc}}/availableRooms(from=2027-01-03,to=2027-01-05,guests=3)

### 35. Free rooms for the night of 30 December
GET {{svc}}/availableRooms(from=2026-12-30,to=2026-12-31)

### 36. Dates the wrong way round
GET {{svc}}/availableRooms(from=2027-01-05,to=2027-01-03)

### 37. A date is missing
GET {{svc}}/availableRooms(from=2027-01-03)

### 38. A date that doesn't exist
GET {{svc}}/availableRooms(from=2027-13-03,to=2027-01-05)
```

| Request | Result |
| --- | --- |
| 33. 3 to 5 Jan | `200`: 101, 103, 201, 203, 301, 302, 401, 402. Taken: **202** (Rohan, 3 to 5 Jan) and **102** (Sara, 4 to 6 Jan) |
| 34. 3 guests | `200`: 301, 302 (Suite, 3), 401, 402 (Family, 4) |
| 35. 30 Dec | `200`: all except **101** (Vikram) and **301** (Meera), who are checked in. 203 is free: Meera Pillai's 010 booking ends on the 30th |
| 36. Wrong way round | `400` "to must be after from" |
| 37. Missing `to` | `400` "Provide the missing value.": the `not null` check, no code from us |
| 38. Bad date | `400` "Value 2027-13-03 is not a valid Date" |
| `POST` instead of GET | `405`: a function is always GET |

**Try it in the browser too:** paste `http://localhost:4004/odata/v4/hotel/availableRooms(from=2027-01-03,to=2027-01-05)` into the address bar. It just works, because a browser address bar sends GET, and a function is GET.

Notes:
- 401 (Karthik, 5 to 8 Jan) is **free** in 33: he arrives on the 5th, the day our guest leaves.
- Request 33 also works as `availableRooms?from=2027-01-03&to=2027-01-05`, and with quotes `from='2027-01-03'`. We use the bracket style.
- **The results depend on the day** only if you run Topic 5 or other actions first: they change which bookings are active.

## 6.6 And in Fiori?

We **don't** add a button for `availableRooms`. Fiori elements can show a button for an unbound function, and it calls the server, but **it shows no result**: the answer is a list that isn't the page's list, and Fiori has no place to show it. A function like this is made for **other clients**: a booking website, a mobile app, or a custom UI.

Bound actions and the unbound action got buttons. Functions mostly serve as **questions from code**.

## 6.7 Files at the end of this topic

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

    return super.init()
  }
}
```

---

**Common mistakes**
- **Sending a body with POST:** `405`. Functions take their inputs **in the URL** and are called with GET.
- **`from=03-01-2027`:** dates must be written `YYYY-MM-DD`. A wrong format gives `404` "Invalid resource path"; a right format with an impossible date (month 13) gives `400` "is not a valid Date".
- **Forgetting a parameter's name:** `availableRooms(2027-01-03,2027-01-05)` gives `404` "Invalid resource path". Write `from=…,to=…`.
- **Writing `checkInDate: { '<=': to }`:** then a guest leaving on the 3rd blocks a guest arriving on the 3rd. Use `<` and `>`.
- **Counting cancelled bookings as taken:** keep the `status: { in: ['B', 'I'] }` filter.
- **Using `function` but changing data inside it:** CAP won't stop you, but it breaks the promise of GET (Topic 8). If it changes data, make it an action.

---

[← Topic 5: markNoShows(), an unbound action](05-unbound-action-no-shows.md) · [All topics](README.md) · Next: [Topic 7: quote(from, to), a bound function that calculates](07-bound-function-quote.md) →
