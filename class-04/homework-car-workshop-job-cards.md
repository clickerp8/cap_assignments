# Homework, Class 4: Car workshop job cards

**Project:** `workshop-jobs` (a new project) · Fiori app `jobcards`, title "Job Cards" · About 3 hours · VS Code with SAP Fiori tools · localhost:4004 · no JavaScript

A real request from a business user. No step-by-step instructions: use the Class 4 guides (Parts 1 to 6) as your reference, and build it yourself.

## The request

> **From:** Sanjay Deshmukh, owner, Deshmukh Motors (car service workshop), Pune
>
> "Every car that comes in gets a paper job card. It hangs on a board in the office. When a customer calls and asks 'Is my car ready?', my service advisor walks to the board, finds the card and shouts across the floor to the mechanic.
>
> I want the board on a screen. One line per car: the number plate, the customer, the work, who is on it, and where it stands. Cars waiting for parts must jump out in red, so I chase the supplier. Ready cars in green, so we call the customer.
>
> My advisors must be able to open a new job card when a car comes in, and change it during the day. Sometimes they are halfway through a job card when the phone rings. They must not lose what they typed. And please, no typing mechanic names. Last month we had 'Salim', 'Saleem' and 'salim s' for the same man."

## Words you will meet

| Word | Meaning in one sentence |
| --- | --- |
| **Job card** | The workshop's record of one car's visit: what's wrong, what's done, by whom. |
| **Service advisor** | The person at the front desk who talks to customers and opens job cards. |
| **List report** | The Fiori page with filters at the top and a table of rows. |
| **Object page** | The Fiori page for one row, with its details in sections. |
| **Criticality** | A number that gives a field a colour: 1 red, 2 orange, 3 green. |
| **Value help** | The list of allowed choices for a field, like a dropdown. |
| **Draft** | A private working copy that is saved as you type, until you press Save. |

## What IT already did: the model

Create the project with `cds init workshop-jobs --nodejs` and add these files. You will add things to them (US-3 and US-7), but don't remove anything.

**db/common.cds**

```cds
namespace workshop;

// How urgent a job is
type Priority : String(10) enum {
  High;
  Normal;
  Low;
}

// Where a car is in the workshop
type JobStatus : String(20) enum {
  Received;
  InProgress   = 'In Progress';
  WaitingParts = 'Waiting for Parts';
  Ready;
  Delivered;
}
```

**db/schema.cds**

```cds
namespace workshop;

using { cuid, managed } from '@sap/cds/common';
using { workshop.Priority, workshop.JobStatus } from './common';

// A mechanic in the workshop
entity Mechanics {
  key code  : String(5);
      name  : String(100);
      skill : String(50);
}

// A kind of service, like Oil change
entity ServiceTypes {
  key code : String(5);
      name : String(60);
}

// One car in the workshop: one job card
entity JobCards : cuid, managed {
  jobNo         : String(20);
  vehicleNo     : String(15);
  vehicleModel  : String(60);
  customerName  : String(100);
  customerPhone : String(15);
  serviceType   : Association to ServiceTypes;
  complaint     : String(1000);
  mechanic      : Association to Mechanics;
  priority      : Priority default 'Normal';
  status        : JobStatus default 'Received';
  promisedDate  : Date;
  estimate      : Decimal(10,2);
  tasks         : Composition of many JobTasks on tasks.jobCard = $self;
}

// One piece of work on a job card
entity JobTasks : cuid {
  jobCard     : Association to JobCards;
  description : String(200);
  hours       : Decimal(4,1);
  done        : Boolean default false;
}
```

**srv/job-service.cds**

```cds
using workshop from '../db/schema';

service JobService {
  entity JobCards as projection on workshop.JobCards;
  entity JobTasks as projection on workshop.JobTasks;
  @readonly entity Mechanics    as projection on workshop.Mechanics;
  @readonly entity ServiceTypes as projection on workshop.ServiceTypes;
}
```

**db/data/workshop-Mechanics.csv**

```csv
code,name,skill
M01,Ramesh Patil,Engine
M02,Salim Shaikh,Brakes and suspension
M03,Divya Pillai,Electrical and AC
M04,Arjun Das,General service
```

**db/data/workshop-ServiceTypes.csv**

```csv
code,name
GEN,General service
OIL,Oil change
BRK,Brake repair
AC,AC repair
ELE,Electrical
```

**db/data/workshop-JobCards.csv**

```csv
ID,jobNo,vehicleNo,vehicleModel,customerName,customerPhone,serviceType_code,complaint,mechanic_code,priority,status,promisedDate,estimate,createdAt,createdBy,modifiedAt,modifiedBy
ac000000-0000-4000-8000-000000000001,JOB-2026-001,MH12AB1234,Maruti Swift,Nitin Kale,9840000001,GEN,15000 km service,M04,Normal,Delivered,2026-12-18,4500.00,2026-12-18T09:00:00Z,admin,2026-12-18T09:00:00Z,admin
ac000000-0000-4000-8000-000000000002,JOB-2026-002,MH14CD5678,Hyundai Creta,Sunita Rao,9840000002,BRK,Squeaking noise when braking,M02,High,In Progress,2026-12-20,8200.00,2026-12-18T09:00:00Z,admin,2026-12-18T09:00:00Z,admin
ac000000-0000-4000-8000-000000000003,JOB-2026-003,MH12EF9012,Honda City,Farhan Qureshi,9840000003,AC,AC not cooling,M03,Normal,Waiting for Parts,2026-12-21,12500.00,2026-12-18T09:00:00Z,admin,2026-12-18T09:00:00Z,admin
ac000000-0000-4000-8000-000000000004,JOB-2026-004,MH12GH3456,Tata Nexon,Pooja Kulkarni,9840000004,OIL,Oil change and filter,M04,Low,Ready,2026-12-20,2800.00,2026-12-18T09:00:00Z,admin,2026-12-18T09:00:00Z,admin
ac000000-0000-4000-8000-000000000005,JOB-2026-005,MH14IJ7890,Mahindra XUV700,Vivek Jain,9840000005,ELE,Battery drains overnight,M03,High,Received,2026-12-22,3500.00,2026-12-18T09:00:00Z,admin,2026-12-18T09:00:00Z,admin
ac000000-0000-4000-8000-000000000006,JOB-2026-006,MH12KL2345,Toyota Innova,Joseph D'Souza,9840000006,GEN,30000 km service and wheel alignment,M01,Normal,In Progress,2026-12-21,9800.00,2026-12-18T09:00:00Z,admin,2026-12-18T09:00:00Z,admin
ac000000-0000-4000-8000-000000000007,JOB-2026-007,MH12MN6789,Kia Seltos,Ritu Agarwal,9840000007,BRK,Brake pedal feels soft,M02,High,Waiting for Parts,2026-12-23,6400.00,2026-12-18T09:00:00Z,admin,2026-12-18T09:00:00Z,admin
ac000000-0000-4000-8000-000000000008,JOB-2026-008,MH14OP0123,Maruti Baleno,Amit Shah,9840000008,OIL,Oil change,,Low,Received,2026-12-24,2500.00,2026-12-18T09:00:00Z,admin,2026-12-18T09:00:00Z,admin
```

**db/data/workshop-JobTasks.csv**

```csv
ID,jobCard_ID,description,hours,done
ad000000-0000-4000-8000-000000000001,ac000000-0000-4000-8000-000000000001,Change engine oil,1,true
ad000000-0000-4000-8000-000000000002,ac000000-0000-4000-8000-000000000001,Replace air filter,0.5,true
ad000000-0000-4000-8000-000000000003,ac000000-0000-4000-8000-000000000002,Replace front brake pads,2,true
ad000000-0000-4000-8000-000000000004,ac000000-0000-4000-8000-000000000002,Check brake discs,1,false
ad000000-0000-4000-8000-000000000005,ac000000-0000-4000-8000-000000000003,Replace AC compressor,4,false
ad000000-0000-4000-8000-000000000006,ac000000-0000-4000-8000-000000000004,Change engine oil,1,true
ad000000-0000-4000-8000-000000000007,ac000000-0000-4000-8000-000000000006,Change engine oil,1,true
ad000000-0000-4000-8000-000000000008,ac000000-0000-4000-8000-000000000006,Wheel alignment,1.5,false
ad000000-0000-4000-8000-000000000009,ac000000-0000-4000-8000-000000000007,Bleed brake fluid,1.5,false
```

Check: `http://localhost:4004/odata/v4/job/JobCards/$count` says **8**.

## User stories

**US-1. The board on a screen.** As a service advisor, I want a list of all job cards.
- Generate a Fiori elements **List Report Page** app with the SAP Fiori application generator: module `jobcards`, title "Job Cards", main entity `JobCards`, navigation entity `tasks`.
- Columns: Job No, Vehicle No, Model, Customer, Service, Mechanic, Priority, Status, Promised for.

**US-2. Find a car fast.** As a service advisor, I want filters for Status, Priority, Mechanic and Service.

**US-3. Colours.** As the owner, I want colours that I see from across the room.
- Status: **Waiting for Parts** red, **Ready** and **Delivered** green, everything else orange.
- Priority: **High** red, **Normal** orange, **Low** green.
- The colours show in the list and on the object page.

**US-4. One car, one page.** As a service advisor, I want to click a car and see everything about it.
- Page title: the vehicle number. Under it: the job number.
- Section **Vehicle and customer**: vehicle number, model, customer, phone.
- Section **Work**: service, complaint, mechanic, priority, status, promised date, estimate.
- Section **Tasks**: a table with task, hours and done.
- Every field has a proper label (like "Vehicle No", "Promised for", "Estimate (INR)"), not the technical name.

**US-5. No more typing names.** As the owner, I want the mechanic and the service picked from a dropdown.
- The list and the page show the **name** ("Salim Shaikh", "Brake repair"), never the code ("M02", "BRK").
- The Mechanic and Service filters are dropdowns too.
- The complaint gets a big text box.

**US-6. Create and change, safely.** As a service advisor, I want to create a new job card and edit an existing one, and never lose half-typed work.
- The list has a **Create** button. The object page has **Edit**, **Save** and **Discard**.
- Tasks can be added inside the job card.

**US-7. No half-empty job cards.** As the owner, I want these rules when someone presses **Save**:
- Job No, Vehicle No, Customer and Phone are required.
- Status and priority accept only the values in `common.cds`.
- The mechanic and the service must exist.
- A task needs a description.

**US-8. Proof over HTTP.** In `test.http`: create a draft, add a task to it, save it, and count the real job cards (9).

## Try it in the app

1. Create a job card for **MH12QR4567**, Honda Amaze, customer Neeta Bhosale, phone 9840000009, General service, mechanic Ramesh Patil, promised for 26 Dec. Add a task "Change engine oil", 1 hour. Save.
2. Create a job card with only the vehicle number and press Save. It must refuse and point at the empty fields.
3. Open JOB-2026-003 (Honda City). Press Edit, change the status to Ready, then close the browser tab without saving. Open the app again: the draft is still there, and you can Save it.

## Rules

- No JavaScript.
- After the generator runs, change only `db/schema.cds` and `app/jobcards/annotations.cds` (and `test.http`).

## Stretch (optional)

Sanjay says: *"When I open a car, I want the status and the estimate big, at the top, before anything else."* Show them in the object page **header**, with the status in its colour.

## Send your result

Post three screenshots in the class WhatsApp group:
1. The list with all colours and names (no codes).
2. The object page of JOB-2026-007 (Kia Seltos).
3. The error you get in "Try it" step 2.
