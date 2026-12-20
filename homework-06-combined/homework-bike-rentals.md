# Homework 6 (combined, Classes 1 to 5): City bike rentals

**Project:** `bike-rentals` (a new project) · Fiori app `rentals`, title "Rentals" · About 5 to 6 hours · VS Code with SAP Fiori tools · localhost:4004

This homework uses everything from Classes 1 to 5 in one app. It's a real request from a business owner. There are no step-by-step instructions. Use the guides of all five classes as your reference. Do the parts in order: each part builds on the one before.

## The request

> **From:** Kiran Shetty, owner, CityRide Rentals, Bengaluru
>
> "We rent bikes, scooters and e-bikes by the hour from three branches: Koramangala, Indiranagar and Whitefield. Customers book on WhatsApp, and the counter writes the rental in a register.
>
> Every week something goes wrong. Last Saturday we gave the same Activa to two customers for the same morning. A counter boy wrote 150 rupees an hour for a scooter that costs 70. A customer brought back a bike with a broken mirror, the counter wrote it in the register, and the branch manager heard about it a week later.
>
> One rental can have several bikes, for example a family takes two scooters. Each bike can be out for a different number of hours.
>
> At month end I want to know how much each branch earned, which months were good, and which bikes earn the most. I also need a bill with GST for every rental.
>
> And I want a proper screen at the counter. No more register."

## Words you will meet

| Word | Meaning in one sentence |
| --- | --- |
| **Branch** | One shop of the business, with its own bikes and manager. |
| **Rate per hour** | What one bike costs for one hour. Each bike has its own rate. |
| **Rental** | One customer taking one or more bikes from one branch, on one day, from a start time. |
| **ID proof** | A document that proves who the customer is. Here, the driving licence number. |
| **Booked / Out / Returned** | Reserved but not taken yet / the customer has the bikes / the bikes are back. |

## Sample data

Create these CSV files under `db/data` (use `cds add data` for the right names and headers once your model is ready). The namespace is `rentals`.

**db/data/rentals-Branches.csv**

```csv
code,name,city,manager,managerEmail
KRM,Koramangala,Bengaluru,Deepak Hegde,deepak@cityride.example
IND,Indiranagar,Bengaluru,Swati Rao,swati@cityride.example
WHF,Whitefield,Bengaluru,Imran Pasha,imran@cityride.example
```

**db/data/rentals-Bikes.csv**

```csv
code,model,kind,ratePerHour,branch_code
KRM-01,Hero Splendor,Bike,60.00,KRM
KRM-02,Honda Activa,Scooter,70.00,KRM
KRM-03,Ather 450X,E-bike,90.00,KRM
IND-01,Royal Enfield Classic 350,Bike,150.00,IND
IND-02,TVS Jupiter,Scooter,70.00,IND
WHF-01,Bajaj Pulsar 150,Bike,80.00,WHF
WHF-02,Ola S1 Pro,E-bike,100.00,WHF
```

**db/data/rentals-Customers.csv**

```csv
ID,name,phone,email,idProof,createdAt,createdBy,modifiedAt,modifiedBy
c2000000-0000-4000-8000-000000000001,Aditya Rao,9850000001,aditya@example.com,KA0120190001234,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
c2000000-0000-4000-8000-000000000002,Nisha Verma,9850000002,nisha@example.com,KA0320200005678,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
c2000000-0000-4000-8000-000000000003,Tom Becker,9850000003,tom@example.de,DE1234567,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
c2000000-0000-4000-8000-000000000004,Ishaan Gupta,9850000004,,KA0520210009012,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
c2000000-0000-4000-8000-000000000005,Meghna Pai,9850000005,meghna@example.com,KA0420180003456,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
```

**db/data/rentals-Rentals.csv**

```csv
ID,rentalNo,customer_ID,branch_code,rentalDate,startTime,status,damageReported,damageNote,createdAt,createdBy,modifiedAt,modifiedBy
d2000000-0000-4000-8000-000000000001,RNT-2026-001,c2000000-0000-4000-8000-000000000001,KRM,2026-11-07,09:00:00,Returned,false,,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
d2000000-0000-4000-8000-000000000002,RNT-2026-002,c2000000-0000-4000-8000-000000000002,IND,2026-11-14,10:00:00,Returned,false,,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
d2000000-0000-4000-8000-000000000003,RNT-2026-003,c2000000-0000-4000-8000-000000000003,WHF,2026-11-21,08:00:00,Returned,true,Scratch on left mirror,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
d2000000-0000-4000-8000-000000000004,RNT-2026-004,c2000000-0000-4000-8000-000000000004,KRM,2026-11-28,15:00:00,Cancelled,false,,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
d2000000-0000-4000-8000-000000000005,RNT-2026-005,c2000000-0000-4000-8000-000000000005,IND,2026-12-05,09:00:00,Returned,false,,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
d2000000-0000-4000-8000-000000000006,RNT-2026-006,c2000000-0000-4000-8000-000000000001,KRM,2026-12-12,11:00:00,Returned,false,,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
d2000000-0000-4000-8000-000000000007,RNT-2026-007,c2000000-0000-4000-8000-000000000002,WHF,2026-12-19,10:00:00,Returned,false,,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
d2000000-0000-4000-8000-000000000008,RNT-2026-008,c2000000-0000-4000-8000-000000000003,IND,2027-01-09,09:00:00,Booked,false,,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
d2000000-0000-4000-8000-000000000009,RNT-2026-009,c2000000-0000-4000-8000-000000000005,KRM,2027-01-09,10:00:00,Booked,false,,2026-12-01T09:00:00Z,admin,2026-12-01T09:00:00Z,admin
```

**db/data/rentals-RentalItems.csv**

```csv
ID,rental_ID,bike_code,hours,rate
e2000000-0000-4000-8000-000000000001,d2000000-0000-4000-8000-000000000001,KRM-01,4,60.00
e2000000-0000-4000-8000-000000000002,d2000000-0000-4000-8000-000000000001,KRM-02,4,70.00
e2000000-0000-4000-8000-000000000003,d2000000-0000-4000-8000-000000000002,IND-01,8,150.00
e2000000-0000-4000-8000-000000000004,d2000000-0000-4000-8000-000000000003,WHF-02,6,100.00
e2000000-0000-4000-8000-000000000005,d2000000-0000-4000-8000-000000000004,KRM-03,3,90.00
e2000000-0000-4000-8000-000000000006,d2000000-0000-4000-8000-000000000005,IND-01,10,150.00
e2000000-0000-4000-8000-000000000007,d2000000-0000-4000-8000-000000000005,IND-02,10,70.00
e2000000-0000-4000-8000-000000000008,d2000000-0000-4000-8000-000000000006,KRM-03,5,90.00
e2000000-0000-4000-8000-000000000009,d2000000-0000-4000-8000-000000000007,WHF-01,6,80.00
e2000000-0000-4000-8000-000000000010,d2000000-0000-4000-8000-000000000008,IND-01,6,150.00
e2000000-0000-4000-8000-000000000011,d2000000-0000-4000-8000-000000000009,KRM-01,3,60.00
e2000000-0000-4000-8000-000000000012,d2000000-0000-4000-8000-000000000009,KRM-02,3,70.00
```

`RentalItems` has a `rate` column so the sample data is complete. For **new** rentals, the app fills in the rate itself (Part E).

## Part A: The shop's data (Class 1)

**A-1. Branches, bikes and customers.** As the owner, I want my branches, bikes and customers in the app.
- Branch: name, city, manager's name, manager's email.
- Bike: model, kind (Bike, Scooter or E-bike), rate per hour, and the branch it belongs to.
- Customer: name, phone, email, ID proof (driving licence number).
- Customers get a generated ID and the "who created or changed it" fields.

**A-2. A service.** One service `RentalService` (at `/odata/v4/rental`) for the counter, with all entities. Branches and bikes are read-only in it: the counter can't add bikes.

**A-3. Proof.** In `test.http`: read the bikes of the Koramangala branch only.

## Part B: Rentals and the rules on data (Class 2)

**B-1. Shared building blocks** in `db/common.cds`:
- A type for money with 2 decimals.
- The rental status with exactly four values: **Booked**, **Out**, **Returned**, **Cancelled**.
- An aspect for contact fields (phone and email) that customers use. Phone is required and has exactly 10 digits.

**B-2. Own keys.** Branches and bikes already have codes the staff know (`KRM`, `KRM-01`). Use those codes as keys, not generated IDs.

**B-3. A rental with its bikes.** One rental has a rental number, a customer (required), a branch (required), a date (required), a start time (required), a status, "damage reported" (yes/no, default no) and a damage note. It has one or more rental lines. Each line has a bike (required), hours (required) and the rate per hour.
- A new rental is **Booked** unless someone says otherwise.
- The rental and its lines are created together, and deleted together.

**B-4. Checks.**
- Status: only the four values.
- Hours on a line: 1 to 12.
- The customer, the branch and every bike must exist.

**B-5. Amount per line.** Each line shows its amount = hours × rate. Nobody types it.

**B-6. Proof.** Read RNT-2026-005 with its lines and amounts. Create a customer with a 6-digit phone (400).

## Part C: The owner's reports (Class 3)

**C-1. A safe report service.** `ReportService` (at `/odata/v4/report`), everything read-only.

**C-2. Rentals, flat.** Rental number, date, status, customer name and branch name, not IDs.

**C-3. Money per branch.** One row per branch: bikes rented, hours, revenue.

**C-4. Money per month.** One row per year and month: bikes rented, revenue.

**C-5. Top 5 bikes.** First a report of what each bike earned (hours, revenue). Then, built on it, only the top 5.

**C-6. Bills.** One row per rental, built with an **explicit join** between rental lines and rentals: rental number, date, customer name, total, GST at 18%, and grand total.

**Rule for C-3 to C-6:** count only **Returned** rentals. That's money the shop has received.

> The 18% GST here is simplified for practice. Ask an accountant for the real rules.

## Part D: The counter app (Class 4)

**D-1. The list.** Generate a Fiori elements List Report app with the generator: module `rentals`, title "Rentals", main entity `Rentals`, navigation entity `items`. Columns: Rental No, Customer, Branch, Date, Start, Status, Damage reported.

**D-2. Filters.** Branch, Status, Date.

**D-3. Colours.** Status: Cancelled red, Out orange, Returned green, Booked grey (no colour).

**D-4. The rental page.** Title: rental number. Under it: the customer's name. Sections **Rental** (customer, branch, date, start, status), **Bikes** (a table: bike, hours, rate, amount), **Damage** (damage reported, damage note in a big text box). Every field has a proper label.

**D-5. Names, not codes.** The customer, branch and bike show names, never IDs or codes alone. Branch and bike are dropdowns. Show the bike as "Honda Activa (KRM-02)".

**D-6. Create and edit.** Create, Edit, Save and Discard, with draft. The counter can't type the rate: it is read-only on the screen.

## Part E: The rules in JavaScript (Class 5)

With draft on, your handlers run when the user presses **Save**: `CREATE` for a new rental, `UPDATE` for a changed one. Over HTTP, that's the `draftActivate` request.

**E-1. Rental number.** Every new rental gets the next number, like `RNT-2026-010`, read from the database.

**E-2. The right bikes at the right rate.** On every save:
- A rental needs at least one bike: "Add at least one bike".
- Every bike must belong to the rental's branch: "IND-02 belongs to another branch (IND)".
- Copy each bike's rate per hour into the line, whatever was sent. No more wrong prices.

**E-3. No bike out twice.** A new rental is refused (409) if one of its bikes is already Booked or Out in another rental on the same date, and the times overlap. A line runs from the rental's start time for its number of hours. Message: "KRM-01 is already rented on 2027-01-09 in RNT-2026-009".

**E-4. Closed is closed.** A Returned or Cancelled rental can't be changed: "Rental RNT-2026-001 is returned and cannot be changed".

**E-5. Tell the branch manager.** When a rental is saved as **Returned** with damage reported, print an email in the terminal to that branch's manager, with the rental number, the customer and the damage note.

**E-6. Proof.** In `test.http`, with drafts: create and save a new rental (201, number and rates filled in), try a double booking (409), return RNT-2026-008 with damage (200 and the email), and try to change RNT-2026-001 (400).

## Hints

- `Time` values like `'10:30:00'` can't be added to. Turn them into minutes after midnight first.
- Use `req.error` when several problems can be shown together, and `req.reject` when one is enough.
- In `SELECT ... where`, a path like `'rental.status'` follows the association.
- A draft's key has two parts: `Rentals(ID=...,IsActiveEntity=false)`.

## Check yourself

| Check | Expected (tested) |
| --- | --- |
| RNT-2026-005 | IND-01 10 h × 150 = 1500, IND-02 10 h × 70 = 700 |
| Money per branch | Indiranagar 3400 · Koramangala 970 · Whitefield 1080 |
| Money per month | Nov 2026: 2320 · Dec 2026: 3130 |
| Top bike | IND-01 Royal Enfield Classic 350, 18 h, 2700 |
| Bill RNT-2026-001 | total 520, GST 93.60, grand total 613.60 |
| New rental for Nisha, KRM-03, 9 Jan 12:00, 2 h | RNT-2026-010 (the year you run it), rate 90, amount 180 |
| KRM-01 on 9 Jan 11:00 for 2 h | 409, already in RNT-2026-009 |

Branch, month and bike totals all add up to **5450**. If yours is higher, cancelled or booked rentals are in.

## Send your result

Post four screenshots in the class WhatsApp group:
1. The Rentals list with colours.
2. The rental page of RNT-2026-005 with its bikes and amounts.
3. `RevenueByBranch` in the browser.
4. The damage email in the terminal.
