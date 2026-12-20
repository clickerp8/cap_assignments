# Homework, Class 5: Meeting room bookings

**Project:** `room-bookings` (a new project) · About 3 hours · VS Code · localhost:4004 · JavaScript event handlers

A real request from a business user. No step-by-step instructions: use the Class 5 guides (Topics 1 to 8) as your reference, and build it yourself.

## The request

> **From:** Anil Kapoor, Office Administrator, BrightSoft Technologies, Bengaluru
>
> "We have three meeting rooms and one shared Excel sheet for bookings. Every week two teams walk into the Boardroom at the same time, both sure they booked it. People book rooms for last Tuesday by mistake, or from 7 in the morning when the building is still locked. Someone booked the Huddle Room for nine people. It has four chairs.
>
> The Boardroom is special. Directors use it for clients, so I approve every Boardroom booking. Today people message me on WhatsApp and I miss half of them.
>
> I want an app that says no at the moment someone books wrongly, tells them exactly why, and tells me when a Boardroom booking needs my OK."

## Words you will meet

| Word | Meaning in one sentence |
| --- | --- |
| **Overlap** | Two bookings of the same room whose times share at least one minute. |
| **Approval** | The room owner's yes, needed before a booking is final. |
| **409 Conflict** | The HTTP answer for "your request clashes with data that's already there". |
| **Event handler** | A JavaScript function that CAP calls when something happens, like a new booking. |

## What IT already built

Create the project with `cds init room-bookings --nodejs`, then add these files.

**db/schema.cds**

```cds
namespace rooms;

using { cuid, managed } from '@sap/cds/common';

// Where a booking stands
type BookingStatus : String(10) enum {
  Requested;   // waiting for the room owner
  Confirmed;   // the room is yours
  Cancelled;   // given back
}

// A person in the office
entity Employees : cuid {
  name  : String(100) @mandatory;
  email : String(100);
}

// A meeting room
entity Rooms {
  key code          : String(5);
      name          : String(50) @mandatory;
      capacity      : Integer;
      needsApproval : Boolean default false;   // the owner must say yes
      owner         : Association to Employees; // who looks after the room
}

// One booking of one room, on one day, from a start to an end time
entity Bookings : cuid, managed {
  bookingNo : String(20);
  room      : Association to Rooms @mandatory;
  bookedBy  : Association to Employees @mandatory;
  purpose   : String(100) @mandatory;
  date      : Date @mandatory;
  startTime : Time @mandatory;
  endTime   : Time @mandatory;
  attendees : Integer default 1;
  status    : BookingStatus default 'Confirmed';
}
```

**srv/booking-service.cds**

```cds
using rooms from '../db/schema';

service BookingService {
  entity Bookings as projection on rooms.Bookings;
  @readonly entity Rooms     as projection on rooms.Rooms;
  @readonly entity Employees as projection on rooms.Employees;
}
```

**db/data/rooms-Employees.csv**

```csv
ID,name,email
e1000000-0000-4000-8000-000000000001,Anil Kapoor,anil.kapoor@brightsoft.example
e1000000-0000-4000-8000-000000000002,Shreya Ghosh,shreya.ghosh@brightsoft.example
e1000000-0000-4000-8000-000000000003,Manoj Tiwari,manoj.tiwari@brightsoft.example
e1000000-0000-4000-8000-000000000004,Lata Menon,lata.menon@brightsoft.example
```

**db/data/rooms-Rooms.csv**

```csv
code,name,capacity,needsApproval,owner_ID
BRD,Boardroom,12,true,e1000000-0000-4000-8000-000000000001
HUD,Huddle Room,4,false,e1000000-0000-4000-8000-000000000001
TRN,Training Room,20,false,e1000000-0000-4000-8000-000000000004
```

**db/data/rooms-Bookings.csv**

```csv
ID,bookingNo,room_code,bookedBy_ID,purpose,date,startTime,endTime,attendees,status,createdAt,createdBy,modifiedAt,modifiedBy
b2000000-0000-4000-8000-000000000001,BKG-2026-001,BRD,e1000000-0000-4000-8000-000000000002,Quarterly sales review,2027-01-11,10:00:00,12:00:00,10,Confirmed,2026-12-15T09:00:00Z,admin,2026-12-15T09:00:00Z,admin
b2000000-0000-4000-8000-000000000002,BKG-2026-002,HUD,e1000000-0000-4000-8000-000000000003,Interview: Java developer,2027-01-11,11:00:00,12:00:00,3,Confirmed,2026-12-15T09:00:00Z,admin,2026-12-15T09:00:00Z,admin
b2000000-0000-4000-8000-000000000003,BKG-2026-003,TRN,e1000000-0000-4000-8000-000000000004,New joiner training,2027-01-12,09:00:00,13:00:00,15,Confirmed,2026-12-15T09:00:00Z,admin,2026-12-15T09:00:00Z,admin
b2000000-0000-4000-8000-000000000004,BKG-2026-004,BRD,e1000000-0000-4000-8000-000000000003,Client demo: Apex Bank,2027-01-12,14:00:00,16:00:00,8,Requested,2026-12-15T09:00:00Z,admin,2026-12-15T09:00:00Z,admin
b2000000-0000-4000-8000-000000000005,BKG-2026-005,HUD,e1000000-0000-4000-8000-000000000002,Team stand-up,2027-01-12,09:30:00,10:00:00,4,Cancelled,2026-12-15T09:00:00Z,admin,2026-12-15T09:00:00Z,admin
```

Check: `http://localhost:4004/odata/v4/booking/Bookings/$count` says **5**.

## User stories

**US-1. Simple checks, no code.** As the office admin, I want obvious mistakes refused with annotations only (in a new file `srv/booking-annotations.cds`).
- The end time must be after the start time: "End time must be after the start time".
- At least one person attends, and no more than the room's capacity: "Too many people for this room".

**US-2. A booking number.** As the office admin, I want every new booking to get the next number, like `BKG-2026-006`, so that people can quote it.
- Nobody sends the number. The app reads the highest number in the database and adds 1.
- The number survives a restart (so don't keep it in a variable).

**US-3. Office rules, all at once.** As an employee, I want to see **every** mistake in my booking at once, not one at a time.
- No booking for a day in the past.
- Rooms can be booked only between 08:00 and 20:00.
- A booking is at most 4 hours.
- A booking with all three mistakes returns **400** with three messages.

**US-4. No double booking.** As an employee, I want the app to refuse a room that is already taken.
- Same room, same date, and the times overlap: refuse with **409** and say who has the room, from when to when, and the booking number.
- A booking that starts exactly when another ends (12:00 to 13:00 after 10:00 to 12:00) is fine.
- Cancelled bookings don't count. Their slot is free again.

**US-5. Approval rooms.** As the office admin, I want bookings of rooms that need approval (`needsApproval`) to start as **Requested**. All other bookings start as **Confirmed**, whatever the request sends.

**US-6. Cancelled is final.** As the office admin, I want a cancelled booking locked. Any change answers **400**: "Booking BKG-2026-005 is cancelled and cannot be changed".

**US-7. Tell the room owner.** As the office admin, I want a message when a booking needs my approval. After a **Requested** booking is saved, print an email in the terminal, to the room's owner, with the booking number, who booked, the room, the date, the times and the purpose. (A real email comes later in the course. The terminal is our outbox for now.)

**US-8. Proof.** A `test.http` with: a free Huddle Room slot (201), a Boardroom booking (201, Requested, email in the terminal), a double booking (409), a booking right after another (201), the slot of the cancelled stand-up (201), three mistakes at once (400, three messages), end before start (400), nine people in the Huddle Room (400), and a change to the cancelled booking (400).

## Hints

- `Time` values look like `'10:30:00'`, and `Date` values like `'2027-01-11'`. Because they always have the same length, you can compare them as text: `'09:00:00' < '10:30:00'` is true.
- Two bookings overlap when the existing one **starts before the new one ends** and **ends after the new one starts**.
- `new Date().toISOString().slice(0, 10)` gives today's date as text.
- In an `after('CREATE')` handler, read the new booking from `req.data`.

## Rules

- Checks that need only the booking's own fields (and a path like `room.capacity`) go in annotations. Checks that need other bookings or today's date go in JavaScript.
- Use `req.error` when the user should see all mistakes together, and `req.reject` when one problem is enough to stop.

## Stretch (optional)

Anil says: *"Yesterday someone moved their Boardroom meeting to a time that was already taken. The app let them."* Run the overlap check also when a booking is **changed**. A change that doesn't move the booking (for example only the number of people) must still work: a booking doesn't clash with itself.

Test: move BKG-2026-004 (Apex Bank demo) to 11 Jan, 11:00 to 12:00. Expected: **409**.

## Check yourself

| Request | Expected |
| --- | --- |
| Free Huddle Room slot | 201, `bookingNo` BKG-2026-006 (the year is the year you run it), `status` Confirmed |
| Boardroom, 13 Jan | 201, `status` Requested, an email to Anil Kapoor in the terminal |
| Boardroom, 11 Jan 11:30 to 12:30 | 409, "BRD is already booked from 10:00:00 to 12:00:00 by Shreya Ghosh (BKG-2026-001)" |
| Training Room, 1 Dec 2026, 07:00 to 13:00 | 400, three messages |

## Send your result

Post three screenshots in the class WhatsApp group:
1. The 409 answer for the double booking.
2. The 400 answer with three messages.
3. The approval email in the terminal.
