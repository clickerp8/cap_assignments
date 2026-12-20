# Homework, Class 1: The gym front desk

**Project:** `gym-membership` (a new project, not the class app) · About 90 minutes · VS Code · localhost:4004 · no JavaScript

This is a real request, written the way a business user would write it. There are no step-by-step instructions. Use the Class 1 guide and the P1 Customer Sales assignment as your reference, and build it yourself.

## The request

> **From:** Meena Reddy, owner, FitZone Gym, Hyderabad
>
> "We have about 300 members and I keep them all in a notebook at the front desk. Every morning someone asks me 'Which plan is Ravi on?' or 'How many people are on the yearly plan?' and I turn pages for five minutes. When someone pauses or leaves, I cross out their name, and then nobody can read it.
>
> I want a simple app. My front-desk staff should see every member, their phone number and their plan. I should be able to open a plan and see everyone on it. And nobody should be able to add a member without a phone number, because that's how we call them when their plan runs out."

## Words you will meet

| Word | Meaning in one sentence |
| --- | --- |
| **User story** | One small need of a business user, written as "As a ..., I want ..., so that ...". |
| **Acceptance check** | A test that proves the story is done. If every check passes, the story is done. |
| **Entity** | One kind of business object, like Members. It becomes a database table. |
| **Association** | A link from one entity to another, like a member to their plan. |

## User stories

**US-1. Plans.** As the gym owner, I want the plans we sell stored in the app, so that staff stop quoting the wrong price.
- Each plan has a short code (like `MON`), a name, how many months it runs, a price and a currency.
- Currency is INR unless someone says otherwise.
- A plan without a code or a name is refused.

**US-2. Members.** As front-desk staff, I want every member stored with their details, so that I can find anyone in seconds.
- Each member has a member number (like `GYM-001`), a name, a phone number, an email, the date they joined, and a status.
- Status is one of **Active**, **Paused** or **Left**. A new member is **Active** unless someone says otherwise.
- Member number, name and phone are required. A member without a phone number is refused.

**US-3. Member on a plan.** As front-desk staff, I want each member linked to one plan, so that I can answer "Which plan is Ravi on?"
- A member points to exactly one plan.
- Opening a plan shows all its members.

**US-4. The front-desk screen.** As front-desk staff, I want a screen, not raw data.
- A Fiori list of **Members** with columns Member No, Name, Phone, Plan (the plan's name, not an ID), Joined and Status.
- Filters for Status and Joined.
- A Fiori list of **Plans**. Clicking a plan opens a page with its name as the title and a table of its members.

**US-5. Proof.** As the owner, I want proof it works before I stop using the notebook. Create a `test.http` with requests that:
1. Read all plans.
2. Read all members with the name of their plan.
3. Read the Yearly plan with all its members.
4. Read only Active members, newest joiner first.
5. Add a new member, Deepa Nair, phone 9800000007, joined today, on the Quarterly plan (**201 Created**).
6. Try to add a member with no phone (**400 Bad Request**).
7. Fatima comes back after her break: change her status to Active.
8. Add a new plan: `HLF`, Half-yearly, 6 months, 7500 INR.

## Sample data

Use these exact values, so your results match everyone else's. Put them in CSV files under `db/data`. Use `cds add data` to get the files with the right names and headers.

**Plans**

| ID | planCode | name | months | price |
| --- | --- | --- | --- | --- |
| b0000000-0000-4000-8000-000000000001 | MON | Monthly | 1 | 1500.00 |
| b0000000-0000-4000-8000-000000000002 | QTR | Quarterly | 3 | 4000.00 |
| b0000000-0000-4000-8000-000000000003 | YRL | Yearly | 12 | 14000.00 |

**Members** (the last column is the plan's code; in the CSV, use the plan's ID)

| ID | memberNo | name | phone | email | joinDate | status | plan |
| --- | --- | --- | --- | --- | --- | --- | --- |
| c0000000-0000-4000-8000-000000000001 | GYM-001 | Anita Desai | 9800000001 | anita@example.com | 2026-01-10 | Active | YRL |
| c0000000-0000-4000-8000-000000000002 | GYM-002 | Ravi Kumar | 9800000002 | ravi@example.com | 2026-03-02 | Active | QTR |
| c0000000-0000-4000-8000-000000000003 | GYM-003 | Fatima Sheikh | 9800000003 | | 2026-05-15 | Paused | MON |
| c0000000-0000-4000-8000-000000000004 | GYM-004 | Karan Malhotra | 9800000004 | karan@example.com | 2026-07-01 | Active | YRL |
| c0000000-0000-4000-8000-000000000005 | GYM-005 | Lakshmi Iyer | 9800000005 | lakshmi@example.com | 2026-09-20 | Active | MON |
| c0000000-0000-4000-8000-000000000006 | GYM-006 | Joseph Mathew | 9800000006 | | 2026-10-05 | Left | QTR |

## Rules

- Use `cuid` and `managed` on every entity.
- Use the namespace `gym` and a service called `GymService` (it runs at `/odata/v4/gym`).
- No JavaScript. Everything in this homework is CDS, CSV and annotations.

## Stretch (optional)

Meena adds: *"Two of our trainers give personal coaching. I want to know who trains whom."*

- Add **Trainers** (name, speciality). Vikram Rao, Weight training, trains Ravi and Karan. Sneha Kulkarni, Yoga, trains Anita.
- A member has at most one trainer, and most have none.
- Add a request that reads Vikram with the members he trains.

## Check yourself

1. Yearly plan with its members: **Anita Desai** and **Karan Malhotra**.
2. Active members, newest first: Lakshmi, Karan, Ravi, Anita (before you run requests 5 and 7).
3. Request 6 answers **400** with the message "Provide the missing value." for `phone`.

## Send your result

Post two screenshots in the class WhatsApp group:
1. The Fiori page of the **Yearly** plan with its members table.
2. Request 6 in `test.http` showing **400 Bad Request**.
