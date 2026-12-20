# Homework, Class 2: Clinic prescriptions

**Project:** `clinic-prescriptions` (a new project) · About 2.5 hours · VS Code · localhost:4004 · no JavaScript

A real request from a business user. No step-by-step instructions: use the Class 2 guides (Part A and Part B) as your reference, and build it yourself.

## The request

> **From:** Dr. Suresh Menon, Sunshine Family Clinic, Kochi
>
> "Our three doctors still write prescriptions on paper. Last month the pharmacy gave a patient 120 days of tablets because the '12' looked like '120'. Another time a doctor wrote a medicine we don't even stock.
>
> One prescription is one visit: one doctor, one patient, and a few medicines. For each medicine we write how many a day and for how many days, and the pharmacist works out how many to hand over. If we tear up a prescription, its lines must go with it. Nobody wants loose medicine lines with no prescription.
>
> And please, no more typos in the status. Last week someone wrote 'Dispenced' and the report missed it."

## Words you will meet

| Word | Meaning in one sentence |
| --- | --- |
| **Prescription** | A doctor's written order for medicines for one patient. |
| **Dispensed** | The pharmacy has handed the medicines to the patient. |
| **Composition** | A link where the child is part of the parent, so it is created and deleted with it. |
| **Deep insert** | Creating a parent and its children in one request. |
| **Calculated field** | A field CAP works out from other fields, so nobody types it. |

## User stories

**US-1. Shared building blocks.** As the developer, I want shared types in one file, so that a change is made once.
- A type `Units` for counts of tablets, spoons or puffs.
- A status type with exactly three values: **Issued**, **Dispensed**, **Cancelled**.
- A reusable aspect `Contact` with phone and email. Doctors and patients both use it.
- Phone is required and must be exactly 10 digits.

**US-2. Doctors, patients and medicines.** As the clinic manager, I want our doctors, patients and medicines stored.
- Doctor: name (required), speciality, plus the contact fields.
- Patient: patient number (required), name (required), date of birth, plus the contact fields.
- Medicine: the pharmacy already uses shelf codes like `PCM500`. Use the **code as the key**, not a generated ID. Each medicine has a name (required) and a form (Tablet, Syrup ...).

**US-3. Prescriptions with lines.** As a doctor, I want to write a prescription with several medicines at once.
- A prescription has a number (required), a date, a status, notes, one doctor (required) and one patient (required).
- A new prescription is **Issued** unless someone says otherwise.
- Each line has a medicine (required), units per day (required), number of days (required) and instructions like "after food".
- The prescription and all its lines are created in **one request**.
- Deleting a prescription deletes its lines.

**US-4. Safety checks.** As the pharmacist, I want the app to refuse dangerous or wrong data.
- Status must be one of the three values. "Dispenced" or "Done" is refused.
- Units per day: 1 to 6. Days: 1 to 90.
- The doctor, the patient and every medicine must exist. A medicine code that isn't in our list is refused.

**US-5. Total units.** As the pharmacist, I want each line to show the total units to hand over (units per day × days), so that I never work it out by hand.
- Nobody types this number. It is always right, even if someone changes the days.

**US-6. Patient history.** As a doctor, I want one request that shows a patient with all their prescriptions, the doctor of each one, and every line with the medicine name.

**US-7. Proof.** Create a `test.http` with requests that prove US-3 to US-6:
1. RX-2026-001 with its lines and total units.
2. Meera Joshi's full history (US-6).
3. A new prescription RX-2026-006 for Arav Singh by Dr. Aisha Khan, with Cetirizine (1 a day, 5 days) and Paracetamol syrup (3 a day, 3 days), in one request (**201**).
4. A prescription with status "Done" (**400**).
5. A line with 8 a day for 120 days (**400**, two errors).
6. A line with medicine code `XYZ999` (**400**).
7. A prescription without a doctor (**400**).
8. A patient with phone `12345` (**400**).
9. Delete RX-2026-005, which was written twice by mistake (**204**), and prove its line is gone.
10. The pharmacist's question: every line with more than 50 units.

## Sample data

Use these values. Create the CSV files under `db/data` with `cds add data`.

**Doctors**

| ID | name | speciality | phone | email |
| --- | --- | --- | --- | --- |
| d0000000-0000-4000-8000-000000000001 | Dr. Suresh Menon | General physician | 9811100001 | suresh@clinic.example |
| d0000000-0000-4000-8000-000000000002 | Dr. Aisha Khan | Paediatrics | 9811100002 | aisha@clinic.example |
| d0000000-0000-4000-8000-000000000003 | Dr. Rohan Gupta | Cardiology | 9811100003 | rohan@clinic.example |

**Patients**

| ID | patientNo | name | dateOfBirth | phone | email |
| --- | --- | --- | --- | --- | --- |
| e0000000-0000-4000-8000-000000000001 | PAT-001 | Meera Joshi | 1985-04-12 | 9822200001 | meera@example.com |
| e0000000-0000-4000-8000-000000000002 | PAT-002 | Arav Singh | 2019-08-30 | 9822200002 | |
| e0000000-0000-4000-8000-000000000003 | PAT-003 | Gopal Krishnan | 1958-11-02 | 9822200003 | gopal@example.com |
| e0000000-0000-4000-8000-000000000004 | PAT-004 | Sara Thomas | 1993-02-21 | 9822200004 | sara@example.com |

**Medicines**

| code | name | form |
| --- | --- | --- |
| PCM500 | Paracetamol 500 mg | Tablet |
| AMX250 | Amoxicillin 250 mg | Capsule |
| CET10 | Cetirizine 10 mg | Tablet |
| SAL100 | Salbutamol 100 mcg | Inhaler |
| ATR10 | Atorvastatin 10 mg | Tablet |
| PCMSYR | Paracetamol syrup 120 mg/5 ml | Syrup |

**Prescriptions**

| ID | rxNo | rxDate | status | doctor | patient | notes |
| --- | --- | --- | --- | --- | --- | --- |
| f0000000-0000-4000-8000-000000000001 | RX-2026-001 | 2026-12-01 | Dispensed | Menon | Meera | Fever and sore throat |
| f0000000-0000-4000-8000-000000000002 | RX-2026-002 | 2026-12-03 | Dispensed | Khan | Arav | Child with fever |
| f0000000-0000-4000-8000-000000000003 | RX-2026-003 | 2026-12-05 | Issued | Gupta | Gopal | Cholesterol follow-up |
| f0000000-0000-4000-8000-000000000004 | RX-2026-004 | 2026-12-08 | Issued | Menon | Sara | Seasonal allergy and wheezing |
| f0000000-0000-4000-8000-000000000005 | RX-2026-005 | 2026-12-10 | Cancelled | Menon | Meera | Written twice by mistake |

**Prescription lines** (use any IDs you like, for example `10000000-0000-4000-8000-000000000001` to `...007`)

| prescription | medicine | perDay | days | instructions |
| --- | --- | --- | --- | --- |
| RX-2026-001 | PCM500 | 3 | 5 | After food |
| RX-2026-001 | AMX250 | 3 | 7 | After food |
| RX-2026-002 | PCMSYR | 3 | 3 | 5 ml each time |
| RX-2026-003 | ATR10 | 1 | 90 | At night |
| RX-2026-004 | CET10 | 1 | 10 | At night |
| RX-2026-004 | SAL100 | 2 | 30 | When breathless |
| RX-2026-005 | PCM500 | 3 | 5 | After food |

In the CSV files, use the IDs (and medicine codes), not the names.

## Rules

- Namespace `clinic`, service `ClinicService` (at `/odata/v4/clinic`).
- Types, enum and aspect in `db/common.cds`. Entities in `db/schema.cds`.
- No JavaScript. Every rule above is done with CDS only.

## Stretch (optional)

The nurse asks: *"Before a doctor prescribes, I want to see the patient's allergies. An allergy belongs to one patient only. Nobody looks at allergies on their own."*

- Add allergies (substance, reaction) to Patients **without** creating a separate entity yourself.
- Create a new patient, Imran Ali (PAT-005, phone 9822200005), with an allergy to Penicillin (skin rash) in one request.

## Check yourself

1. RX-2026-001: Paracetamol 15 units, Amoxicillin 21 units.
2. Lines with more than 50 units: Atorvastatin (90) and Salbutamol (60).
3. After request 9, `PrescriptionLines/$count` is one less than before.

## Send your result

Post two screenshots in the class WhatsApp group:
1. Request 3 showing **201 Created** with both lines and their `totalUnits`.
2. Request 5 showing **400** with both error messages.
