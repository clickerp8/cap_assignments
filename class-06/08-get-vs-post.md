# Class 6, Topic 8: GET vs POST, why reads and writes are kept apart

[← Topic 7: quote(from, to), a bound function that calculates](07-bound-function-quote.md) · [All topics](README.md) · Next: [Topic 9: Fiori extras, grey out buttons that don't fit](09-grey-out-buttons.md) →

**New terms**
- **Safe:** a request that **doesn't change** anything on the server. Asking twice, or a hundred times, does no harm.
- **Idempotent:** doing it **twice has the same effect as once**. "Set the light to ON" is idempotent; "press the light switch" is not.
- **Cacheable:** a copy of the answer may be **kept and reused** (by the browser or a proxy) for a while, instead of asking the server again.
- **Proxy:** a computer between the client and our server, for example a company network gateway, that passes requests on and can keep copies.
- **Retry:** sending the same request again because the first answer never arrived (bad network, timeout).

---

## 8.1 The rule we followed all day

| | Function (GET) | Action (POST) |
| --- | --- | --- |
| Our examples | `availableRooms`, `quote` | `checkIn`, `cancel`, `checkOut`, `markNoShows` |
| Changes data? | never | yes |
| Safe? | **yes** | no |
| Idempotent? | **yes**: same question, same answer | **not by itself**: we must make it so |
| Cacheable? | **allowed** | **no** |
| Inputs | in the URL | in the body |

This is reason 6 from Topic 1, **correct HTTP semantics**. HTTP has a promise built in: **GET only reads, POST may change something.** Browsers, proxies and programs everywhere trust that promise. CAP keeps it for us: functions only answer GET, actions only answer POST.

## 8.2 Demo 1: a link can't check anyone in

Open these two in the **browser address bar** (a browser address bar always sends GET):

```
http://localhost:4004/odata/v4/hotel/RoomTypes('DLX')/quote(from=2027-01-03,to=2027-01-05)
http://localhost:4004/odata/v4/hotel/Bookings(b1000000-0000-4000-8000-000000000004)/checkIn
```

| URL | Result |
| --- | --- |
| `quote` | the price as JSON |
| `checkIn` | `405` "Method Not Allowed" |

**Why this matters:** links get opened by accident, by link previews in chat apps, by search robots, by the browser preloading pages. If `checkIn` worked with GET, pasting the link into a chat could check a guest in. With POST, only a program that **means it** can.

## 8.3 Demo 2: retries, and why our actions check the status first

Save a file first (fresh data). Imagine the front desk presses **Check out**, and the Wi-Fi drops before the answer arrives. Did it work? The safe thing is to **try again**. What happens?

```http
### 44. Meera checks out
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000003)/checkOut
Content-Type: application/json

{}

### 45. The same again, as a retry
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000003)/checkOut
Content-Type: application/json

{}

### 46. How many invoices are there?
GET {{svc}}/Invoices?$count=true&$top=0

### 47. Ask for a quote three times
GET {{svc}}/RoomTypes('DLX')/quote(from=2027-01-03,to=2027-01-05)
```

| Request | Result |
| --- | --- |
| 44. First check-out | `200`, invoice INV-2027-001 |
| 45. Retry | `409` "… cannot be checked out: status is O" |
| 46. Count | `"@odata.count": 2`: INV-2026-001 from the sample data plus **one** new one, not two |
| 47. Quote, 3 times | `8960` every time, nothing changes |

- A **function** is idempotent by nature: it never changes anything.
- An **action** is not, by nature: a careless `checkOut` would write **two bills** on a retry. Ours is safe because the first line checks the status: the second call finds `O` and stops. The same for `checkIn` and `cancel`. `markNoShows` is safe because a second run finds nothing left to mark (Topic 5).

> **Rule for your own actions:** check the state first, so a retry can't do the step twice.

Browsers and many HTTP tools also know this: they **may repeat a GET on their own** after a network error, but **never a POST**. A browser asks "Confirm form resubmission?" before sending a POST again.

## 8.4 Demo 3: caching

**What CAP does by default:** look at the response headers of request 47 (in VS Code's REST Client, the answer shows them at the top). There is **no `Cache-Control`** header, for GET or POST. So by default nobody keeps a copy, and every request reaches the server.

**What GET allows:** because a function's answer is safe to reuse, **we may allow caching**. Room prices don't change every minute, so for `quote` we can say "keep this for 5 minutes". In the `quote` handler, before `const rate = …`:

```js
      req.http?.res.set('Cache-Control', 'public, max-age=300')   // caches may keep this answer 5 minutes
```

Send request 47 again. The headers now show:

```
HTTP/1.1 200 OK
Cache-Control: public, max-age=300
```

A browser or proxy may now answer the same question from its copy for 5 minutes, without bothering our server.

- `req.http?.res`: the raw HTTP response behind the request. The `?.` means "only if there is one", so the code also works when the function is called from code, not over HTTP.
- **Never do this for an action.** A POST answer is about **one** change; reusing it would mean pretending a check-out happened without doing it. HTTP caches don't reuse POST answers anyway.

> **Only for answers that may be a bit old.** `availableRooms` changes with every booking. A 5-minute-old answer could show a room that was just booked, so we **don't** cache it.

## 8.5 What to remember

1. **Reads are functions (GET), changes are actions (POST).** Never change data in a function.
2. A link, a preview or a robot can only ever **read**.
3. Functions are safe to repeat. **Actions must be made safe to repeat**: check the state first.
4. GET answers **may** be cached. Allow it only where a slightly old answer is fine.

## 8.6 Files at the end of this topic

**`srv/hotel-service.js`** (only `quote` changed: the `Cache-Control` line)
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

      req.http?.res.set('Cache-Control', 'public, max-age=300')   // caches may keep this answer 5 minutes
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
- **"The browser shows 405 for my action, so it's broken."** No: actions need POST. Test them in `test.http` or with the Fiori button.
- **Writing a function that changes data** ("getAndMarkAsRead"): CAP won't stop you, but a link preview or a retry would then change data. Make it an action.
- **An action that does the step again on a retry:** always check the current state first (`if (booking.status !== 'I') …`).
- **Caching a function whose answer changes often** (availableRooms): guests see rooms that are already gone. Cache only slow-changing answers.
- **`req.http.res.set(...)` without `?.`:** works over HTTP, but can crash when the function is called from other code, not over HTTP, because then there is no `req.http`.

---

[← Topic 7: quote(from, to), a bound function that calculates](07-bound-function-quote.md) · [All topics](README.md) · Next: [Topic 9: Fiori extras, grey out buttons that don't fit](09-grey-out-buttons.md) →
