# Class 6, Topic 0: The starter project, hotel bookings

[All topics](README.md) · Next: [Topic 1: Why CRUD isn't enough: actions and functions](01-why-crud-is-not-enough.md) →

**New terms**
- **Starter project:** a ready-made project that everyone starts from, so class time goes to the new topic.
- **Booking status:** where a booking is in its life: Booked, Checked in, Checked out, Cancelled or No-show.
- **Draft:** a private working copy that Fiori edits until you press Save.
- **CRUD:** the four standard operations on data: Create, Read, Update, Delete. CAP gives them to every entity for free.

---

## 0.1 The story

**Hotel Sagar** is a small hotel with 10 rooms. The front desk uses our app for:

| Step | Who | What happens in real life |
| --- | --- | --- |
| Book | guest or front desk | a room is reserved for some nights |
| Check in | front desk | the guest arrives and gets the key |
| Check out | front desk | the guest leaves, the hotel writes the **invoice** |
| Cancel | guest | the booking is called off, maybe with a fee |
| No-show | night audit | the guest never came |

```
  Booked ──check in──► Checked in ──check out──► Checked out
    │
    ├────cancel─────► Cancelled
    └────no-show────► No-show
```

Today the app has **only CRUD**: you can create, read, change and delete bookings. In this class we see why that isn't enough for a hotel, then build the hotel's real steps as **actions** and its questions as **functions**.

## 0.2 Get the starter project

Everyone starts from the **same finished starter**, so class time goes to actions and functions.

1. Copy the folder [`starter/hotel-bookings`](starter/hotel-bookings/) to your machine (or Codespace).
2. In a terminal inside it:

```bash
npm install
code .
```

The sections 0.3 to 0.8 show every file of the starter, for reference. **Don't type them**, just read along while we tour the project.

## 0.3 The data model: `db/schema.cds`

```cds
namespace hotel;

using { cuid, managed } from '@sap/cds/common';

// B = Booked, I = Checked in, O = Checked out, C = Cancelled, N = No-show
type BookingStatus : String(1) enum {
  Booked     = 'B';
  CheckedIn  = 'I';
  CheckedOut = 'O';
  Cancelled  = 'C';
  NoShow     = 'N';
}

entity RoomTypes {
  key code      : String(10);
      name      : String(50);
      rate      : Decimal(10, 2);   // price for one night, in INR
      maxGuests : Integer;
}

entity Rooms {
  key number : String(5);
      type   : Association to RoomTypes;
      floor  : Integer;
}

entity Guests {
  key ID    : String(10);
      name  : String(100) @mandatory;
      phone : String(20);
      email : String(100);
}

entity Bookings : cuid, managed {
  bookingNo    : String(20);        // filled by code: BK-2027-001, ...
  guest        : Association to Guests;
  room         : Association to Rooms;
  checkInDate  : Date @mandatory;
  checkOutDate : Date @mandatory;
  guests       : Integer default 1;
  status       : BookingStatus default 'B';
  invoices     : Association to many Invoices on invoices.booking = $self;
}

entity Invoices : cuid, managed {
  invoiceNo  : String(20);
  booking    : Association to Bookings;
  nights     : Integer;
  roomAmount : Decimal(10, 2);      // nights x rate
  tax        : Decimal(10, 2);      // sample rule for class: 12% of roomAmount
  total      : Decimal(10, 2);      // roomAmount + tax
}
```

What's in it:
- `RoomTypes`: Standard, Deluxe, Family, Suite, each with a **rate per night**.
- `Rooms`: 10 rooms, each of one type.
- `Guests`: 6 guests.
- `Bookings`: who, which room, from when to when, and the status. `invoices` links to the invoices of this booking.
- `Invoices`: written at check-out: nights, room amount, tax and total.
- `BookingStatus` is an `enum`: the allowed letters B, I, O, C, N.

> The 12% tax is a simple **sample rule for class**, not real GST.

## 0.4 Sample data: `db/data/`

Create these five files. The file name must be `<namespace>-<Entity>.csv`, and the values are separated by `;`.

**`db/data/hotel-RoomTypes.csv`**
```csv
code;name;rate;maxGuests
STD;Standard;2500;2
DLX;Deluxe;4000;2
FAM;Family;5500;4
STE;Suite;8000;3
```

**`db/data/hotel-Rooms.csv`**
```csv
number;type_code;floor
101;STD;1
102;STD;1
103;STD;1
201;DLX;2
202;DLX;2
203;DLX;2
301;STE;3
302;STE;3
401;FAM;4
402;FAM;4
```

**`db/data/hotel-Guests.csv`**
```csv
ID;name;phone;email
G001;Ananya Rao;+91 98450 11111;ananya.rao@example.com
G002;Vikram Singh;+91 98450 22222;vikram.singh@example.com
G003;Meera Pillai;+91 98450 33333;meera.pillai@example.com
G004;Rohan Das;+91 98450 44444;rohan.das@example.com
G005;Sara Khan;+91 98450 55555;sara.khan@example.com
G006;Karthik Menon;+91 98450 66666;karthik.menon@example.com
```

**`db/data/hotel-Bookings.csv`**
```csv
ID;bookingNo;guest_ID;room_number;checkInDate;checkOutDate;guests;status
b1000000-0000-4000-8000-000000000001;BK-2026-001;G001;201;2026-12-20;2026-12-22;2;O
b1000000-0000-4000-8000-000000000002;BK-2026-002;G002;101;2026-12-28;2027-01-02;1;I
b1000000-0000-4000-8000-000000000003;BK-2026-003;G003;301;2026-12-29;2026-12-31;2;I
b1000000-0000-4000-8000-000000000004;BK-2026-004;G004;202;2027-01-03;2027-01-05;2;B
b1000000-0000-4000-8000-000000000005;BK-2026-005;G005;102;2027-01-04;2027-01-06;1;B
b1000000-0000-4000-8000-000000000006;BK-2026-006;G006;401;2027-01-05;2027-01-08;4;B
b1000000-0000-4000-8000-000000000007;BK-2026-007;G001;201;2027-01-10;2027-01-12;2;B
b1000000-0000-4000-8000-000000000008;BK-2026-008;G002;302;2026-12-26;2026-12-28;2;C
b1000000-0000-4000-8000-000000000009;BK-2026-009;G004;103;2026-12-27;2026-12-29;1;B
b1000000-0000-4000-8000-000000000010;BK-2026-010;G003;203;2026-12-29;2026-12-30;1;B
```

**`db/data/hotel-Invoices.csv`**
```csv
ID;invoiceNo;booking_ID;nights;roomAmount;tax;total
e1000000-0000-4000-8000-000000000001;INV-2026-001;b1000000-0000-4000-8000-000000000001;2;8000;960;8960
```

The 10 bookings at a glance:

| Booking | Guest | Room | Dates | Status | Used later for |
| --- | --- | --- | --- | --- | --- |
| BK-2026-001 | Ananya Rao | 201 Deluxe | 20 to 22 Dec | Checked out (O) | has invoice INV-2026-001 (8,960) |
| BK-2026-002 | Vikram Singh | 101 Standard | 28 Dec to 2 Jan | Checked in (I) | check-out |
| BK-2026-003 | Meera Pillai | 301 Suite | 29 to 31 Dec | Checked in (I) | check-out |
| BK-2026-004 | Rohan Das | 202 Deluxe | 3 to 5 Jan | Booked (B) | check-in, cancel |
| BK-2026-005 | Sara Khan | 102 Standard | 4 to 6 Jan | Booked (B) | check-in |
| BK-2026-006 | Karthik Menon | 401 Family | 5 to 8 Jan | Booked (B) | extend stay |
| BK-2026-007 | Ananya Rao | 201 Deluxe | 10 to 12 Jan | Booked (B) | room availability |
| BK-2026-008 | Vikram Singh | 302 Suite | 26 to 28 Dec | Cancelled (C) | |
| BK-2026-009 | Rohan Das | 103 Standard | 27 to 29 Dec | Booked (B), but the day has passed | no-show |
| BK-2026-010 | Meera Pillai | 203 Deluxe | 29 to 30 Dec | Booked (B), but the day has passed | no-show |

## 0.5 The service: `srv/hotel-service.cds`

```cds
using { hotel as db } from '../db/schema';

service HotelService {
  entity Bookings as projection on db.Bookings;
  entity Invoices as projection on db.Invoices;
  @readonly entity RoomTypes as projection on db.RoomTypes;
  @readonly entity Rooms     as projection on db.Rooms;
  @readonly entity Guests    as projection on db.Guests;
}
```

- `Bookings` and `Invoices` can be read and changed (full CRUD).
- Room types, rooms and guests are master data: `@readonly` here.
- The URL is `/odata/v4/hotel` (CAP takes the service name without "Service").

## 0.6 The handlers we already know: `srv/hotel-service.js`

Two handlers of the kind we wrote before. No actions yet.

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

    return super.init()
  }
}
```

- The booking number is read from the last one in the database, like the claim number before.
- `['CREATE', 'UPDATE']`: one handler for two events.
- `req.error` collects the message; CAP sends it once all `before` handlers are done.

> The number uses the **current year**. In 2027 the sample data has no `BK-2027-…` yet, so the first new booking is `BK-2027-001`.

## 0.7 The Fiori screens: `srv/annotations.cds`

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
    { Value: status }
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
```

A list page of bookings, and an object page with **General** and **Invoices**.

The last lines switch on **draft** for bookings. Fiori elements shows **Create** and **Edit** buttons only for entities with draft.
- **Draft:** a private working copy of a record. You edit the copy; **Save** copies it to the real record, **Discard Draft** throws it away.
- `bookingNo @readonly`: the user can't type a booking number; our handler gives it.

## 0.8 The test file: `test.http`

```http
@server = http://localhost:4004
@svc = {{server}}/odata/v4/hotel

### 1. All bookings, with guest, room and invoices
GET {{svc}}/Bookings?$expand=guest,room,invoices&$orderby=bookingNo

### 2. Short list: number, room, dates, status
GET {{svc}}/Bookings?$select=bookingNo,room_number,checkInDate,checkOutDate,status&$orderby=bookingNo

### 3. Room types and their rate per night
GET {{svc}}/RoomTypes

### 4. Rooms with their type
GET {{svc}}/Rooms?$expand=type

### 5. A new booking: Sara, Deluxe room 203, 15 to 17 Jan
POST {{svc}}/Bookings
Content-Type: application/json

{
  "IsActiveEntity": true,
  "guest_ID": "G005",
  "room_number": "203",
  "checkInDate": "2027-01-15",
  "checkOutDate": "2027-01-17",
  "guests": 2
}

### 6. BAD: check-out before check-in
POST {{svc}}/Bookings
Content-Type: application/json

{
  "IsActiveEntity": true,
  "guest_ID": "G006",
  "room_number": "402",
  "checkInDate": "2027-01-20",
  "checkOutDate": "2027-01-18"
}
```

## 0.9 Prove it

```bash
cds watch
```

In the terminal, look for `serving HotelService` with `impl: 'srv/hotel-service.js'`.

| Request | Expected result |
| --- | --- |
| 2. Short list | `200`, 10 bookings BK-2026-001 to 010 |
| 3. Room types | 4 types: Standard 2500, Deluxe 4000, Family 5500, Suite 8000 |
| 5. New booking | `201`, `"bookingNo": "BK-2027-001"`, `"status": "B"` (the number uses the current year, so the first new booking in 2027 is 001) |
| 6. Check-out before check-in | `400` "Check-out date must be after the check-in date" |
| 1. All bookings | BK-2026-001 has one invoice with `"total": "8960.00"` |

> **Why `"IsActiveEntity": true` in requests 5 and 6?** With draft, a plain POST creates a **draft**, not a real booking (it gets no booking number and isn't in the list). `IsActiveEntity: true` says "create the real record directly". Reading, PATCH and DELETE with the short URL `Bookings(…)` work as before.

Open `http://localhost:4004`, click **Fiori preview** next to `Bookings`. You see the list of bookings with **Create** and **Delete**. Click **BK-2026-004**: the object page shows the booking and its invoices, with **Edit** and **Delete** (`images/topic-00-object-page.png`).

Try **Create**: fill guest `G005`, room `203`, two dates, then press **Create** at the bottom right (for a new record the button is called Create, not Save). The new booking gets the next number: BK-2027-001 (or 002 if you already sent request 5).

> **Where do these buttons come from?** Fiori reads `$metadata`. `Bookings` is full CRUD, so CAP writes no restriction, and "no restriction" means *deletable* to Fiori: **Delete**. Draft adds **Create** and **Edit**. For the `@readonly` entities CAP writes `Deletable = false` (and the same for insert and update), so they get none. CRUD buttons come for free; buttons for business steps, like *Check in*, we add ourselves later.

> `cds watch` keeps the data in memory. Save any file (or restart) to start again with fresh sample data.

---

**Common mistakes**
- **CSV file names:** `hotel-Bookings.csv`, not `Bookings.csv`. The namespace `hotel` must come first, and the entity name is case-sensitive.
- **`room_number`, not `room_ID`:** the key of `Rooms` is `number`, so the foreign key column is `room_number`. The same for `type_code` and `guest_ID`.
- **Commas instead of `;` in the CSV:** the data loads into the wrong columns or not at all.
- **No `impl` line in the terminal:** the JS file must be named exactly like the CDS file: `hotel-service.js` next to `hotel-service.cds`.
- **Request 5 gives `201` but the booking isn't in the list:** `"IsActiveEntity": true` is missing, so you created a draft.
- **`Cannot use import statement outside a module`:** `package.json` needs `"type": "module"`. The starter has it; check you copied the whole folder.

---

[All topics](README.md) · Next: [Topic 1: Why CRUD isn't enough: actions and functions](01-why-crud-is-not-enough.md) →
