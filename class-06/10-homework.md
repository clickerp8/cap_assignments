# Class 6, Topic 10: Homework, Hotel Sagar wants three more things

[← Topic 9: Fiori extras, grey out buttons that don't fit](09-grey-out-buttons.md) · [All topics](README.md)

Start from your project at the end of Topic 9. ---

## Task 1: one price, everywhere (helper function)

**The story.** Vikram stayed 5 nights in a Standard room. Yesterday he asked for a quote and was told **12,600 INR** (with the 5-night discount). Today at check-out his invoice says **14,000 INR**. He is not happy.

The reason: `quote` gives 10% off for 5 nights or more, but `checkOut` doesn't. The price rules live in **two places**.

**Your job**
1. Write **one** helper function, for example `priceFor(nights, rate)`, that returns `roomAmount`, `discount`, `tax` and `total` using the hotel's rules (5+ nights: 10% off; then 12% tax).
2. Use it in **both** `quote` and `generateInvoice`.
3. Add a `discount` field to `Invoices`, and show it in the Invoices table in Fiori.

**Done when**
- Vikram's check-out (BK-2026-002) gives an invoice with total **12,600.00** and discount **1,250.00**.
- `GET /RoomTypes('STD')/quote(from=2026-12-28,to=2027-01-02)` also gives **12,600**.
- `GET /RoomTypes('DLX')/quote(from=2027-01-03,to=2027-01-05)` still gives **8,960** (no discount for 2 nights).

---

## Task 2: extendStay(nights), a bound action with a parameter

**The story.** Karthik Menon (BK-2026-006, Family room 401, 5 to 8 January) loves the hotel and wants to stay **2 more nights**.

**Your job**
1. Add a **bound action** `extendStay(nights : Integer not null) returns Bookings` to `Bookings`.
2. Rules:
   - only **Booked** or **Checked in** bookings can be extended, otherwise `409`,
   - `nights` must be at least 1, otherwise `400`,
   - the **same room** must be free for the extra nights (no other active booking), otherwise `409` with the booking number that blocks it.
3. Move `checkOutDate` by the extra nights and return the booking.
4. Fiori: an **Extend stay** button with a popup titled "Extra nights". It is grey for finished bookings (O, C, N), and the check-out date refreshes after the click.

Hint: the "is the room free?" check is the same overlap rule as `availableRooms` (Topic 6), but for **one room** and **without** this booking itself.

**Done when**
- Karthik +2 nights: `200`, `checkOutDate` **2027-01-10**.
- Ananya (BK-2026-001, checked out) +1: `409`.
- `{ "nights": 0 }`: `400`. No body: `400` "Provide the missing value."
- Create a booking for room 102 from 6 to 8 January, then extend Sara (BK-2026-005, room 102, 4 to 6 January) by 1 night: `409` "Room 102 is booked by BK-2026-0xx in those nights".

---

## Task 3: arrivals(day), an unbound function

**The story.** Every morning the front desk prints a list: **who arrives today?**

**Your job**
1. Add an **unbound function** `arrivals(day : Date not null) returns many Bookings`.
2. It returns all **Booked** bookings whose check-in date is that day, sorted by booking number.

**Done when**
- `GET /arrivals(day=2027-01-03)` gives BK-2026-004 (Rohan).
- `GET /arrivals(day=2027-01-05)` gives BK-2026-006 (Karthik).
- `POST /arrivals(day=2027-01-03)` gives `405`. Explain in one sentence **why**.

---

## Questions to answer in writing (short)

1. Is `extendStay` bound or unbound? Action or function? Why?
2. Why is `arrivals` a function and not an action? Name one thing a browser or proxy may do with its answer that it would never do with an action's answer.
3. Your `extendStay` handler checks the status, although the Fiori button is grey for finished bookings. Why do we need both?

---

[← Topic 9: Fiori extras, grey out buttons that don't fit](09-grey-out-buttons.md) · [All topics](README.md)
