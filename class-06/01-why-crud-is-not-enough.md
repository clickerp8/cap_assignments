# Class 6, Topic 1: Why CRUD isn't enough: actions and functions

[← Topic 0: The starter project, hotel bookings](00-starter-project.md) · [All topics](README.md) · Next: [Topic 2: checkIn(), our first action](02-first-action-checkin.md) →

**New terms**
- **Entity-centric:** the API is built around **things** (bookings, invoices) and what you can do to a thing: create, read, update, delete.
- **Business operation:** a step the business does, with a name and its own rules, such as *check in a guest* or *approve an invoice*.
- **Action:** a named business operation that **changes** data. Called with **POST**.
- **Function:** a named question that only **reads** and **answers**. Called with **GET**.
- **Bound / unbound:** bound belongs to **one record** (this booking); unbound belongs to the **whole service**.

---

## 1.1 The story

Rohan Das arrives at Hotel Sagar for booking **BK-2026-004**. The receptionist must **check him in**. Our app only has CRUD. So how does "check in" work today?

## 1.2 Try it in Fiori: check in by editing

1. `cds watch`, open the **Fiori preview** for `Bookings`.
2. Open **BK-2026-004** (Rohan), press **Edit**.
3. Type `I` into **Status**, press **Save**.

It works: Rohan is "Checked in". Now try the same with `O` on another Booked booking, or a letter like `Z`. That works too.

**It works, but it isn't how a business works.**
- The receptionist has to know that "checked in" is the letter `I`.
- Nothing stops `O` (checked out) for a guest who never arrived, or `Z`.
- Checking out should also **write the bill**. Editing a field can't do that.

A real hotel app has a **Check in** button that does the whole step, with its rules. That's what actions and functions are for.

> Same with `test.http`: `PATCH {{svc}}/Bookings(b1000000-0000-4000-8000-000000000004)` with `{ "status": "O" }` answers `200`.

## 1.3 The core idea

The API CAP gives us for free is **entity-centric**: for each entity, CRUD. That fits "create a booking" or "fix the number of guests".

But many business operations **don't fit** that model. They aren't "change some fields", they're **steps with a name**:

| Business says | Is it "change a field"? |
| --- | --- |
| *Check in* this guest | no: a step with rules (only Booked guests) |
| *Approve* this invoice | no: a step, maybe only for managers |
| *Close* the posting period | no: one step for the whole month, many records |
| *Which rooms are free* from 3 to 5 January? | no: a question, nothing changes |

For these, CAP lets us add our own operations next to CRUD: **actions** and **functions**.

## 1.4 Rule of thumb: action or function?

> **If calling it changes something, make it an action.**
> **If it only answers a question, make it a function.**

A quick test: *would calling it twice do the thing twice?* Checking in twice, approving twice, posting twice: that changes data, so **action**. Asking "which rooms are free?" twice just gives the same answer twice: **function**.

## 1.5 Bound or unbound?

Ask: **is it about one record?**

| | Bound (one record) | Unbound (whole service) |
| --- | --- | --- |
| **Action** (changes, POST) | `checkIn` this booking, `cancel` this booking | `markNoShows`: all missed arrivals at once |
| **Function** (reads, GET) | `quote`: price of **this** room type for some dates | `availableRooms`: all free rooms for some dates |
| URL | `POST /Bookings(…)/checkIn` | `POST /markNoShows` |

That's today's whole class in one table: we build each of these.

## 1.6 Where you meet them in real projects

| Area | Examples | Usually |
| --- | --- | --- |
| **Workflow transitions** (status steps) | submit, approve, reject, cancel, release, check in, check out | bound actions |
| **Document processing** | post goods receipt, create invoice from order, copy a document | bound actions |
| **Mass and period operations** | close posting period, night audit (mark no-shows), recalculate all prices | unbound actions |
| **Integration** | send to payment gateway, send order to S/4HANA, send an email | actions |
| **Calculations and checks** | price quote, tax for an amount, credit check, "can this be checked in?" | functions |
| **Search and reports with inputs** | free rooms between two dates, today's arrivals, revenue per month | functions |

## 1.7 Why we need them

| # | Reason | What it means | Hotel example |
| --- | --- | --- | --- |
| 1 | **Intent and semantics** | the call says **what** the user means, not which field changed | `checkIn`, not "status = I" |
| 2 | **Encapsulated business logic** | all rules of one step live in **one** handler | "only Booked can check in" sits inside `checkIn` |
| 3 | **Non-CRUD results** | an operation can take its own inputs and return its own answer | `cancel(reason)` returns the fee; `checkOut` returns the invoice |
| 4 | **Transactional atomicity** | all changes of one call are saved together, or none | check-out writes the invoice **and** sets the status, or neither |
| 5 | **Fine-grained authorization** | each operation can get its own permission | only the cashier may `checkOut` (a later class) |
| 6 | **Correct HTTP semantics** | reads are GET (safe, cacheable), changes are POST | a link in a chat can't check anyone in |
| 7 | **First-class Fiori elements support** | Fiori makes buttons, popups for parameters, and greys out buttons by annotation | a **Check in** button, a **Reason** popup for cancel |

**Atomicity** means "all or nothing": if anything fails in the middle, nothing of that call is saved.

## 1.8 Bridge

Next topic: we build our first action, **`checkIn()`**, and its button, so the receptionist never has to type `I` again.

---

**Common mistakes**
- **"Functions are for small things, actions for big ones."** No: the question is only *does it change data?*
- **"Bound means it has parameters."** No: bound means it belongs to **one record**. Both bound and unbound can have parameters.
- **Thinking CRUD is wrong.** CRUD is still right for plain data changes, like fixing the number of guests. Actions are for **steps**.

---

[← Topic 0: The starter project, hotel bookings](00-starter-project.md) · [All topics](README.md) · Next: [Topic 2: checkIn(), our first action](02-first-action-checkin.md) →
