# Homework, Class 3: The hotel manager's reports

**Project:** `hotel-reports` (a new project) · About 2.5 hours · VS Code · localhost:4004 · no JavaScript

A real request from a business user. No step-by-step instructions: use the Class 3 guides (Parts 1 to 4) as your reference, and build it yourself.

## The request

> **From:** Kavitha Rao, General Manager, Lakeview Residency, Udaipur
>
> "Our front desk already has a booking app. That part works. My problem is Monday morning. I download every booking to Excel and spend two hours building the same tables: money per month, per room type, per channel, and who our best guests are. Half the time I forget to take out the cancelled bookings, and the numbers are wrong.
>
> I want my own reports, straight from the app. I must not be able to change or delete anything by mistake, and I should not see guests' phone numbers or emails. That's private.
>
> Our accountant also wants the GST on every booking. The rate depends on the price of the room per night."

## Words you will meet

| Word | Meaning in one sentence |
| --- | --- |
| **Revenue** | The money the hotel earns, here the room price before tax. |
| **Channel** | Where the booking came from: Direct (phone or walk-in), Online (a booking website) or Agent (a travel agent). |
| **GST** | India's Goods and Services Tax, added on top of the room price. |
| **Read-only service** | A service that can only be read: create, change and delete are refused. |
| **View** | An entity built from a query, like a saved Excel pivot table that is always up to date. |

## What IT already built

Create the project with `cds init hotel-reports --nodejs`, then add these files exactly. This is the front desk's app. Don't change it: your work is a **new** service.

**db/schema.cds**

```cds
namespace hotel;

using { cuid, managed } from '@sap/cds/common';

// Where a booking is in its life
type BookingStatus : String(12) enum {
  Confirmed;    // booked, guest not yet gone
  CheckedOut;   // stayed and paid
  Cancelled;    // will not come
}

// A person who stays with us
entity Guests : cuid, managed {
  name     : String(100) @mandatory;
  email    : String(100);
  phone    : String(20);
  country  : String(50);
  bookings : Association to many Bookings on bookings.guest = $self;
}

// A kind of room, like Deluxe
entity RoomTypes {
  key code      : String(3);
      name      : String(50);
      basePrice : Decimal(10, 2);   // price per night
}

// One room in the hotel
entity Rooms {
  key roomNo : String(5);
      floor  : Integer;
      type   : Association to RoomTypes;
}

// One stay: one guest, one room, some nights
entity Bookings : cuid, managed {
  bookingNo : String(20) @mandatory;
  guest     : Association to Guests;
  room      : Association to Rooms;
  checkIn   : Date;
  checkOut  : Date;
  nights    : Integer;
  amount    : Decimal(10, 2);       // room price for all nights, before tax
  currency  : String(3) default 'INR';
  channel   : String(10);           // Direct, Online or Agent
  status    : BookingStatus default 'Confirmed';
}
```

**srv/booking-service.cds**

```cds
using hotel from '../db/schema';

// The front desk's service: full access
service BookingService {
  entity Guests    as projection on hotel.Guests;
  entity RoomTypes as projection on hotel.RoomTypes;
  entity Rooms     as projection on hotel.Rooms;
  entity Bookings  as projection on hotel.Bookings;
}
```

**db/data/hotel-Guests.csv**

```csv
ID,name,email,phone,country,createdAt,createdBy,modifiedAt,modifiedBy
a1000000-0000-4000-8000-000000000001,Rahul Sharma,rahul@example.com,9830000001,India,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
a1000000-0000-4000-8000-000000000002,Emily Clark,emily@example.co.uk,447700900001,United Kingdom,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
a1000000-0000-4000-8000-000000000003,Priya Nair,priya@example.com,9830000003,India,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
a1000000-0000-4000-8000-000000000004,Hans Weber,hans@example.de,491510000004,Germany,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
a1000000-0000-4000-8000-000000000005,Ananya Bose,ananya@example.com,9830000005,India,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
a1000000-0000-4000-8000-000000000006,Kenji Sato,kenji@example.jp,819000000006,Japan,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
```

**db/data/hotel-RoomTypes.csv**

```csv
code,name,basePrice
STD,Standard,3500.00
DLX,Deluxe,5500.00
STE,Suite,9000.00
```

**db/data/hotel-Rooms.csv**

```csv
roomNo,floor,type_code
101,1,STD
102,1,STD
201,2,DLX
202,2,DLX
301,3,STE
```

**db/data/hotel-Bookings.csv**

```csv
ID,bookingNo,guest_ID,room_roomNo,checkIn,checkOut,nights,amount,currency,channel,status,createdAt,createdBy,modifiedAt,modifiedBy
b1000000-0000-4000-8000-000000000001,BK-2026-001,a1000000-0000-4000-8000-000000000001,101,2026-10-03,2026-10-05,2,7000.00,INR,Direct,CheckedOut,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000002,BK-2026-002,a1000000-0000-4000-8000-000000000002,301,2026-10-10,2026-10-13,3,27000.00,INR,Online,CheckedOut,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000003,BK-2026-003,a1000000-0000-4000-8000-000000000003,201,2026-10-15,2026-10-16,1,5500.00,INR,Online,CheckedOut,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000004,BK-2026-004,a1000000-0000-4000-8000-000000000004,202,2026-10-20,2026-10-24,4,22000.00,INR,Agent,CheckedOut,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000005,BK-2026-005,a1000000-0000-4000-8000-000000000001,102,2026-10-28,2026-10-29,1,3500.00,INR,Direct,Cancelled,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000006,BK-2026-006,a1000000-0000-4000-8000-000000000005,201,2026-11-02,2026-11-04,2,11000.00,INR,Online,CheckedOut,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000007,BK-2026-007,a1000000-0000-4000-8000-000000000002,301,2026-11-07,2026-11-09,2,18000.00,INR,Online,CheckedOut,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000008,BK-2026-008,a1000000-0000-4000-8000-000000000006,202,2026-11-12,2026-11-17,5,27500.00,INR,Agent,CheckedOut,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000009,BK-2026-009,a1000000-0000-4000-8000-000000000003,101,2026-11-18,2026-11-21,3,10500.00,INR,Direct,CheckedOut,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000010,BK-2026-010,a1000000-0000-4000-8000-000000000004,301,2026-11-25,2026-11-26,1,9000.00,INR,Agent,Cancelled,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000011,BK-2026-011,a1000000-0000-4000-8000-000000000001,201,2026-12-01,2026-12-03,2,11000.00,INR,Direct,CheckedOut,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000012,BK-2026-012,a1000000-0000-4000-8000-000000000006,301,2026-12-05,2026-12-09,4,36000.00,INR,Online,CheckedOut,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000013,BK-2026-013,a1000000-0000-4000-8000-000000000005,102,2026-12-10,2026-12-12,2,7000.00,INR,Online,CheckedOut,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000014,BK-2026-014,a1000000-0000-4000-8000-000000000002,202,2026-12-18,2026-12-21,3,16500.00,INR,Online,Confirmed,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000015,BK-2026-015,a1000000-0000-4000-8000-000000000003,301,2026-12-24,2026-12-26,2,18000.00,INR,Direct,Confirmed,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b1000000-0000-4000-8000-000000000016,BK-2026-016,a1000000-0000-4000-8000-000000000004,101,2026-12-28,2026-12-31,3,10500.00,INR,Agent,Confirmed,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
```

Check: `http://localhost:4004/odata/v4/booking/Bookings/$count` says **16**.

## Part A: Answer the manager's questions with OData (no code)

Kavitha first wants to see what's possible with the front desk service. Write each request in a file `test-report.http`, against `/odata/v4/booking`.

| # | Kavitha asks | Expected |
| --- | --- | --- |
| Q1 | "What lists can this app give me?" | The service document, with 4 entity sets |
| Q2 | "Where is the full description of every field?" | `$metadata` |
| Q3 | "Show me only December bookings." | 6 bookings, BK-2026-011 to 016 |
| Q4 | "Online bookings over 15,000, biggest first, with the guest's name." | BK-2026-012 (Kenji Sato), 002, 007, 014 |
| Q5 | "How many bookings were cancelled? Just the number." | `2` |
| Q6 | "Show me 5 bookings per page, newest check-in first. I want page 2." | BK-2026-011 to 007 |
| Q7 | "Which guests are from India?" | Rahul, Priya, Ananya |
| Q8 | "Which guests' names start with K?" | Kenji Sato |

## Part B: The manager's report service

**US-1. A separate, safe service.** As the manager, I want my own service `ReportService` (at `/odata/v4/report`), so that I can't change bookings by mistake.
- Every entity in it is read-only. A create, change or delete answers **405**.
- It is a new file, `srv/report-service.cds`. The booking service stays as it is.

**US-2. Private details hidden.** As the manager, I want guests without email, phone, `createdBy` and `modifiedBy`.

**US-3. Readable bookings.** As the manager, I want one flat row per booking with booking number, check-in, nights, amount, currency, channel, status, **guest name**, **room number** and **room type name** (like "Suite"), not IDs.

**US-4. Revenue per month.** One row per year and month of check-in: number of bookings, nights and revenue.

**US-5. Revenue per room type.** One row per room type (code and name): bookings, nights and revenue. Hint: a booking knows its room, and a room knows its type.

**US-6. Revenue per channel.** One row per channel: bookings and revenue.

**US-7. Top 3 guests.** First a report of what each guest spent (stays and money). Then, built on that report, only the top 3 by money spent.

**US-8. GST per booking.** For the accountant, one row per booking with booking number, check-in, guest name, guest country, nights, amount, and:
- `pricePerNight` = amount ÷ nights.
- `gstRate`: **18** if the price per night is above 7,500, otherwise **5**.
- `gst` = amount × rate, rounded to 2 decimals.
- `totalWithGst` = amount + gst.
- Build this one with an **explicit join** between bookings and guests, not a path.

> The GST rule here is simplified for practice. Ask an accountant for the real rules.

**Rule for US-4 to US-8:** cancelled bookings are never counted. Confirmed (future) bookings are counted.

**US-9. Proof.** Add to `test-report.http`: every report, a delete through the report service (405), and the GST report filtered to only the bookings taxed at 18%.

## Rules

- No JavaScript.
- Use `@readonly` on every entity of `ReportService`.
- Don't change `db/schema.cds`, the CSV files or `booking-service.cds`.

## Stretch (optional)

Kavitha's IT colleague says: *"You don't always need a view. The app can ask for totals itself."* Get revenue per channel (cancelled left out) from the report's **Bookings** with `$apply`, with no new view. Then write one sentence: when is a view better than `$apply`?

## Check yourself

| Report | Expected (tested) |
| --- | --- |
| Revenue per month | Oct 61,500 · Nov 67,000 · Dec 99,000 |
| Revenue per room type | Deluxe 93,500 · Standard 35,000 · Suite 99,000 |
| Revenue per channel | Agent 60,000 · Direct 46,500 · Online 121,000 |
| Top 3 guests | Kenji Sato 63,500 · Emily Clark 61,500 · Priya Nair 34,000 |
| GST, BK-2026-002 | 9,000 a night, rate 18, GST 4,860, total 31,860 |
| GST, BK-2026-001 | 3,500 a night, rate 5, GST 350, total 7,350 |

All three revenue reports add up to **227,500**. If yours says 240,000, the cancelled bookings are still in.

## Send your result

Post two screenshots in the class WhatsApp group:
1. `RevenueByRoomType` in the browser.
2. `BookingOverview` filtered to 18% GST.
