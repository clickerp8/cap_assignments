# Fiori class, Part 1 of 7: A fresh project

In Class 3, the manager got answers through OData requests in a `.http` file. That works for us, but nobody in the business types `$filter` into a file.

Today a new person uses our app: the **helpdesk agent**. The agent wants a **screen**: a list of tickets, filters, colours, a page for each ticket, and buttons to create and change tickets. We build that screen today, and we write almost no UI code. SAP's **Fiori elements** draws the screen for us from our service and a few notes called **annotations**.

Today's project is an IT helpdesk: employees raise tickets, the helpdesk team works on them. Every new word gets a one-line explanation.

## How every concept works today

Every concept follows the same four beats, as in Class 3.

| Beat | What happens |
| --- | --- |
| 1. The pain | The helpdesk agent asks for something, and the app can't do it yet |
| 2. The concept | One new word, explained in one sentence |
| 3. The fix | We change `annotations.cds` or `schema.cds`, complete file shown |
| 4. The proof | We save, refresh the browser, and see the change |

## The agent's wishes, and the concept that answers each one

| # | The helpdesk agent asks | Concept that answers it |
| --- | --- | --- |
| Part B | "I don't want to type requests. Give me a screen." | The SAP Fiori application generator, Fiori elements List Report and Object Page |
| 1 | "What decides how this screen looks?" | An empty `annotations.cds` and the `using` line |
| 2 | "I don't need the description in the list. Show me the columns I use." | Columns: `UI.LineItem` |
| 3 | "I can't filter by status or priority." | Filters: `UI.SelectionFields` |
| 4 | "When I open a ticket, it's one long form, and I can't see the comments." | Object page annotations: `UI.HeaderInfo`, `UI.FieldGroup`, `UI.Facets` |
| 5 | "The headers say category\_code and assignedTo. Talk to me in my words." | Labels: `@title` |
| 6 | "I can't see at a glance what's urgent." | Colours: calculated fields and `Criticality` |
| 7 | "Show me Hardware, not HARDWARE, and let me pick the category from a short list." | Value help: `Common.Text`, `Common.ValueList`, fixed values |
| 8 | "I can't create or change a ticket from the screen." | Draft: `@odata.draft.enabled` |
| Bonus 9 | "Don't let me save a ticket with a missing or wrong value." | Validation |
| Bonus 10 | "Let me pick Priority and Status from a list too." | Dropdowns with fixed values |

**Two files for the whole day.** After the generator runs, we change only two files:

- `db/schema.cds` for facts about the data that every screen should use: labels (Concept 5) and colour numbers (Concept 6).
- `app/tickets/annotations.cds` for how this one app looks.

Save, then refresh the browser.

## Before you start

Same setup as Class 3, plus one extension:

- Node.js, the CAP tools (`cds -v` works), VS Code with **SAP CDS Language Support** and **REST Client**.
- **New today:** in VS Code, Extensions, install **SAP Fiori tools - Extension Pack**. It brings the application generator. After installing, run **Developer: Reload Window** from the command palette.
- **Internet is required.** The Fiori app loads SAP's UI library (SAPUI5) from `https://sapui5.hana.ondemand.com`. Without internet, the page stays white.

Windows and Mac use the same commands in this guide.

**Reminder:** `cds watch` keeps the data in memory. Every time you save a file, CAP restarts and loads the CSV data again.

# Part A: A fresh project

We start from an empty folder, so everyone starts from the same place. Part A builds the helpdesk model, the service and the data. Nothing here is new: it is all from Classes 1 to 3. We keep the model plain on purpose, with no labels and no colours, so you can see the pain on screen first and fix it later.

## Step 1: Create the project

**Goal:** an empty CAP project, running.

In VS Code, open your course folder (for example `Documents/cap`) with **File → Open Folder**. Open a terminal (**Terminal → New Terminal**) and type:

```bash
cds init helpdesk --nodejs
cd helpdesk
code -r .
```

`code -r .` reopens VS Code on the new folder. If `code` isn't found, use **File → Open Folder** and pick `helpdesk`.

**Open the `helpdesk` folder itself in VS Code, not its parent.** The Fiori generator looks for the CAP project in the folder that is open.

Open a new terminal in the project, then install and start:

```bash
npm install
cds watch
```

**Expected result:** `No models found in db/,srv/,app/,app/*.` That's fine, the project is empty. Keep `cds watch` running.

`cds init` created these folders and files:

| File or folder | What it's for |
| --- | --- |
| `db/` | The data model and the sample data |
| `srv/` | The services, the doors into the data |
| `app/` | Empty until the generator puts the Fiori app here |
| `package.json` | The project's name, its libraries (`@sap/cds`, `@cap-js/sqlite`) and scripts |

**Rule for the whole class:** every command runs **inside** the `helpdesk` folder. The prompt must end with `helpdesk>`.

**Common errors**

| You see | Fix |
| --- | --- |
| `cds` is not recognized (Windows) | Close VS Code fully and open it again |
| `Port 4004 is already in use` | Another `cds watch` is still running. Press Ctrl+C in that terminal, or close it |
| `ERR_UNSUPPORTED_ESM_URL_SCHEME ... Received protocol 'c:'` | You ran `cds watch` in the parent folder. Type `cd helpdesk` |

## Step 2: The data model

**Goal:** tickets, categories and comments. No labels and no colours yet: they come in Concepts 5 and 6.

### File 1: `db/common.cds`

In the `db` folder, create `common.cds`:

```cds
namespace helpdesk;

// How urgent a ticket is. Change the list here, and it changes everywhere.
type Priority : String(10) enum {
  High;
  Medium;
  Low;
}

// The only statuses a ticket can have
type Status : String(15) enum {
  New;
  InProgress = 'In Progress';
  Resolved;
}
```

**What this code does**

| Line | Meaning |
| --- | --- |
| `namespace helpdesk;` | A prefix for every name in the file. The full name of the type is `helpdesk.Priority` |
| `type Priority : String(10) enum { ... }` | A **custom type** with an **enum**: a text of at most 10 characters, and only High, Medium or Low are allowed |
| `High;` | The name and the stored value are the same: `'High'` |
| `InProgress = 'In Progress';` | A name can't have a space, so the name is `InProgress` and the stored value is `'In Progress'` |

Why a separate file? Same reason as `common.cds` in Class 3: types are shared. Change the list here, and the database, the service and the Fiori dropdowns all follow.

### File 2: `db/schema.cds`

In the `db` folder, create `schema.cds`:

```cds
namespace helpdesk;

using { cuid, managed } from '@sap/cds/common';
using { helpdesk.Priority, helpdesk.Status } from './common';

// A type of problem, like Hardware or Network
entity Categories {
  key code : String(20);
      name : String(60);
}

// A support ticket raised by an employee
entity Tickets : cuid, managed {
  title       : String(111) @mandatory;
  description : String(1000);
  @assert.target
  category    : Association to Categories;
  @assert.range
  priority    : Priority default 'Medium';
  @assert.range
  status      : Status   default 'New';
  assignedTo  : String(100);
  comments    : Composition of many Comments on comments.ticket = $self;
}

// A note added to a ticket
entity Comments : cuid, managed {
  ticket : Association to Tickets;
  text   : String(500);
  author : String(100);
}
```

**What this code does, part by part**

The top:

| Line | Meaning |
| --- | --- |
| `namespace helpdesk;` | Every entity is `helpdesk.Tickets`, `helpdesk.Categories`, `helpdesk.Comments`. The tables are `helpdesk_Tickets` and so on |
| `using { cuid, managed } from '@sap/cds/common';` | Two ready-made **aspects** from SAP. `cuid` adds a key `ID` that CAP fills with a unique number (a UUID). `managed` adds `createdAt`, `createdBy`, `modifiedAt`, `modifiedBy`, filled by CAP |
| `using { helpdesk.Priority, helpdesk.Status } from './common';` | Brings in our two types from `common.cds`. `./common` means the file `common.cds` in the same folder |

`Categories`, a short list of problem types:

| Line | Meaning |
| --- | --- |
| `key code : String(20)` | **Our own key**, like `Currencies` in Class 3. A ticket stores the code, for example `HARDWARE` |
| `name : String(60)` | The readable name, for example `Hardware`. We show it on screen in Concept 7 |

`Tickets`, the main entity:

| Line | Meaning |
| --- | --- |
| `entity Tickets : cuid, managed` | A ticket gets `ID`, `createdAt`, `createdBy`, `modifiedAt`, `modifiedBy` for free |
| `title : String(111) @mandatory` | `@mandatory`: CAP refuses a ticket with no title. In the Fiori app, the field gets a red star |
| `@assert.target` on `category` | CAP refuses a category code that isn't in `Categories` |
| `category : Association to Categories` | A **link** to a category. Because the key of Categories is `code`, CAP adds the column `category_code` |
| `@assert.range` on `priority` and `status` | CAP refuses any value that isn't in the enum |
| `default 'Medium'`, `default 'New'` | A new ticket starts with these values. Fiori shows them in a new ticket before anyone types |
| `assignedTo` | Who works on the ticket. A plain name today, to keep it simple |
| `comments : Composition of many Comments on comments.ticket = $self` | **Composition**: comments are **part of** the ticket. Delete the ticket, its comments go too. In Concept 8, they are edited together with the ticket |

`Comments`:

| Line | Meaning |
| --- | --- |
| `ticket : Association to Tickets` | The way back from a comment to its ticket. CAP adds the column `ticket_ID` |
| `text`, `author` | What was written, and by whom |

**Expected result:** `cds watch` restarts. It says there are no services yet.

## Step 3: The service

**Goal:** one service for the helpdesk team: read and change tickets and comments, read categories.

In the `srv` folder, create `ticket-service.cds`:

```cds
using helpdesk from '../db/schema';

service TicketService {
  entity Tickets  as projection on helpdesk.Tickets;
  entity Comments as projection on helpdesk.Comments;
  @readonly entity Categories as projection on helpdesk.Categories;
}
```

**What this code does**

| Line | Meaning |
| --- | --- |
| `using helpdesk from '../db/schema';` | Brings in everything in the `helpdesk` namespace. `../` goes up from `srv` to the project folder, then into `db` |
| `service TicketService { ... }` | One **door** into the data. CAP serves it at `/odata/v4/ticket`: it drops the word `Service` and uses lower case |
| `entity Tickets as projection on helpdesk.Tickets;` | **Exposes** the entity: it gets a web address, `/odata/v4/ticket/Tickets`. All fields, read and write |
| `entity Comments as projection on ...` | The same for comments |
| `@readonly entity Categories ...` | Categories can be read but not changed through this service. It's a list of choices, not something agents edit |

**Expected result:** the terminal shows:

```text
[cds] - serving TicketService {
  at: [ '/odata/v4/ticket' ],
  decl: 'srv/ticket-service.cds:3'
}
```

Open `http://localhost:4004`. You see Tickets, Categories and Comments, all empty.

## Step 4: Sample data

**Goal:** 5 categories, 20 tickets, 4 comments.

Create the folder `db/data`. **Get the three CSV files from the class group** and put them in `db/data`, or copy them from below.

The file names must be exactly `helpdesk-` + entity name + `.csv`: the namespace, a dash, the entity.

**These files use `;` between columns, not `,`.** One comment contains a comma ("Dump analysed in ST22, raised with the SD team"), and with `;` the comma is just text. CAP understands both.

`db/data/helpdesk-Categories.csv`:

```csv
code;name
HARDWARE;Hardware
SOFTWARE;Software
NETWORK;Network
ACCESS;Access and passwords
SAP;SAP system
```

`db/data/helpdesk-Tickets.csv`:

```csv
ID;title;description;category_code;priority;status;assignedTo
d0000000-0000-4000-8000-000000000001;Laptop does not start;Reported by an employee: laptop does not start.;HARDWARE;High;New;Ravi Kumar
d0000000-0000-4000-8000-000000000002;Cannot log in to SAP GUI;Reported by an employee: cannot log in to sap gui.;SAP;High;In Progress;Anita Rao
d0000000-0000-4000-8000-000000000003;Wi-Fi drops every hour;Reported by an employee: wi-fi drops every hour.;NETWORK;Medium;In Progress;Ravi Kumar
d0000000-0000-4000-8000-000000000004;Need access to the sales report;Reported by an employee: need access to the sales report.;ACCESS;Low;Resolved;Chen Wei
d0000000-0000-4000-8000-000000000005;Excel crashes when opening big files;Reported by an employee: excel crashes when opening big files.;SOFTWARE;Medium;New;Chen Wei
d0000000-0000-4000-8000-000000000006;Printer on floor 2 is jammed;Reported by an employee: printer on floor 2 is jammed.;HARDWARE;Low;New;
d0000000-0000-4000-8000-000000000007;Password expired and reset link fails;Reported by an employee: password expired and reset link fails.;ACCESS;High;New;Anita Rao
d0000000-0000-4000-8000-000000000008;VPN is very slow from home;Reported by an employee: vpn is very slow from home.;NETWORK;Medium;Resolved;Ravi Kumar
d0000000-0000-4000-8000-000000000009;Fiori launchpad tile missing;Reported by an employee: fiori launchpad tile missing.;SAP;Medium;In Progress;Anita Rao
d0000000-0000-4000-8000-000000000010;Monitor flickers;Reported by an employee: monitor flickers.;HARDWARE;Low;In Progress;Ravi Kumar
d0000000-0000-4000-8000-000000000011;Outlook stops syncing;Reported by an employee: outlook stops syncing.;SOFTWARE;Medium;New;
d0000000-0000-4000-8000-000000000012;Sales order posting gives a short dump;Reported by an employee: sales order posting gives a short dump.;SAP;High;In Progress;Anita Rao
d0000000-0000-4000-8000-000000000013;New joiner needs a laptop;Reported by an employee: new joiner needs a laptop.;HARDWARE;Medium;New;Ravi Kumar
d0000000-0000-4000-8000-000000000014;Shared drive not visible;Reported by an employee: shared drive not visible.;NETWORK;Low;Resolved;Chen Wei
d0000000-0000-4000-8000-000000000015;Two-factor app lost on new phone;Reported by an employee: two-factor app lost on new phone.;ACCESS;High;Resolved;Chen Wei
d0000000-0000-4000-8000-000000000016;Teams camera not detected;Reported by an employee: teams camera not detected.;SOFTWARE;Low;New;
d0000000-0000-4000-8000-000000000017;Cannot approve purchase order in SAP;Reported by an employee: cannot approve purchase order in sap.;SAP;High;New;Anita Rao
d0000000-0000-4000-8000-000000000018;Keyboard keys stuck;Reported by an employee: keyboard keys stuck.;HARDWARE;Low;Resolved;Ravi Kumar
d0000000-0000-4000-8000-000000000019;Website blocked by firewall;Reported by an employee: website blocked by firewall.;NETWORK;Medium;New;Ravi Kumar
d0000000-0000-4000-8000-000000000020;License for design tool needed;Reported by an employee: license for design tool needed.;SOFTWARE;Low;In Progress;Chen Wei
```

`db/data/helpdesk-Comments.csv`:

```csv
ID;ticket_ID;text;author
c1000000-0000-4000-8000-000000000001;d0000000-0000-4000-8000-000000000002;User is locked after 3 wrong passwords. Unlocking in SU01.;Anita Rao
c1000000-0000-4000-8000-000000000002;d0000000-0000-4000-8000-000000000002;Unlocked. Waiting for the user to confirm.;Anita Rao
c1000000-0000-4000-8000-000000000003;d0000000-0000-4000-8000-000000000003;Replaced the access point on floor 3.;Ravi Kumar
c1000000-0000-4000-8000-000000000004;d0000000-0000-4000-8000-000000000012;Dump analysed in ST22, raised with the SD team.;Anita Rao
```

**How the files match the model**

| CSV header | Comes from |
| --- | --- |
| `ID` | `cuid`. We give fixed IDs so tickets and comments can point to each other |
| `category_code` | The association `category`, plus the key `code` of Categories |
| `ticket_ID` | The association `ticket`, plus the key `ID` of Tickets |
| No `createdAt` or `createdBy` | `managed` fills them when the data is loaded |

What's in the data:

- 20 tickets: 6 High, 7 Medium, 7 Low. 9 New, 6 In Progress, 5 Resolved.
- 3 tickets have no one assigned: the printer, Outlook and the Teams camera.
- Only 3 tickets have comments. **Cannot log in to SAP GUI** has 2. Remember it for Concept 4.

**Expected result:** the terminal shows three `> init from db/data/...` lines. In the browser, `Tickets` has 20 tickets.

**Common errors**

| You see | Fix |
| --- | --- |
| A file has no `init from` line | Its name is wrong, or it isn't in `db/data`. It must start with `helpdesk-` |
| Every field lands in one column, or the load fails | The file was saved with `,` but the header uses `;`, or the other way round. Copy the file again |
| `UNIQUE constraint failed` | A row is in the file twice. Copy the file again |
| An error on the last line | Delete the empty last line |

## Step 5: A http file for today

**Goal:** check the service works before we build a screen on it.

In the project root (next to `package.json`), create `test.http`:

```http
@server = http://localhost:4004
@svc = {{server}}/odata/v4/ticket

### 0. The service document: the lists you can read
GET {{svc}}/

### 1. All tickets with their category
GET {{svc}}/Tickets?$expand=category

### 2. High priority tickets that are still open
GET {{svc}}/Tickets?$filter=priority eq 'High' and status ne 'Resolved'&$select=title,status

### 3. One ticket with its comments
GET {{svc}}/Tickets(d0000000-0000-4000-8000-000000000002)?$expand=comments

### 4. How many tickets?
GET {{svc}}/Tickets/$count

### 5. A wrong priority is refused
POST {{svc}}/Tickets
Content-Type: application/json

{ "title": "Test", "priority": "Urgent" }

### 6. Categories can't be changed
POST {{svc}}/Categories
Content-Type: application/json

{ "code": "PHONE", "name": "Phones" }
```

**Expected results** (tested with cds 10.2.2)

| Request | Status | What you see |
| --- | --- | --- |
| 0 | 200 OK | `Tickets`, `Categories`, `Comments` |
| 1 | 200 OK | 20 tickets. Each has `"category": { "code": "HARDWARE", "name": "Hardware" }` or similar |
| 2 | 200 OK | 5 tickets: Laptop does not start, Cannot log in to SAP GUI, Password expired and reset link fails, Sales order posting gives a short dump, Cannot approve purchase order in SAP |
| 3 | 200 OK | Cannot log in to SAP GUI, with 2 comments by Anita Rao |
| 4 | 200 OK | `20` |
| 5 | 400 | `Enter one of the allowed values: High, Medium, Low.` (code `ASSERT_ENUM`) |
| 6 | 405 | `Entity "TicketService.Categories" is read-only` |

The service works. Every request returns data. Now the question: **would a helpdesk agent work like this all day?**

## Step 6: `$metadata`, the file Fiori reads first

**Goal:** see what a Fiori app reads to build a screen.

Add and send:

```http
### 7. $metadata: the full description of the service
GET {{svc}}/$metadata
```

Recap from Class 3: `$metadata` describes every entity, field, type, key and link. **A Fiori elements app reads `$metadata` first and builds the screen from it.** Find the `priority` field:

```xml
<Annotations Target="TicketService.Tickets/title">
  <Annotation Term="Common.FieldControl" EnumMember="Common.FieldControlType/Mandatory"/>
</Annotations>
<Annotations Target="TicketService.Tickets/priority">
  <Annotation Term="Validation.AllowedValues">
    ...High, Medium, Low...
```

| You wrote in CDS | CAP wrote in `$metadata` | Fiori uses it for |
| --- | --- | --- |
| `enum { High; Medium; Low; }` | `Validation.AllowedValues` | A dropdown with the three values |
| `@mandatory` | `Common.FieldControl` Mandatory | A red star on the field |

These `<Annotation>` lines are **annotations**: notes on the model that tell a screen how to show it.

Now search for `Common.Label`. You find it only on `createdAt`, `createdBy`, `modifiedAt` and `modifiedBy`, with texts like `Created On`. SAP wrote those labels for us in `managed`. Our own fields have none, so a screen can only show their technical names. Keep that in mind for Concept 5.

There is no `UI.LineItem` in the file either, so Fiori doesn't know which columns to show. The generator adds the first ones in Part B, and we write the rest.
