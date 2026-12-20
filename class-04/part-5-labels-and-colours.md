# Fiori class, Part 5 of 7: Labels and colours (Concepts 5 and 6)

## Concept 5: Labels

### The pain

The agent says: *"title, category\_code, assignedTo. Talk to me in my words."* The list, the filters and the form all show technical names.

And the question from Concept 2: why does **Created On** already look good?

### The concept

- **`@title`** gives a field a **label**. CAP writes it into `$metadata` as **`Common.Label`**, and every Fiori screen uses it: column header, filter, form field.
- **Created On** looks good because SAP already wrote `@title` for the fields of `managed` in `@sap/cds/common`. We saw its `Common.Label` in Concept 1. Our own fields have none.
- We write labels in **`db/schema.cds`**, not in the app. A label is a fact about the data. Write it once, and every app and every screen built on it gets it.
- A `Label` inside an annotation still wins over `@title`, but only on that one screen, like **Added on** in Concept 4.

### The fix

This time we change **`db/schema.cds`**. `annotations.cds` stays as it is. Replace the whole of `db/schema.cds` with:

```cds
namespace helpdesk;

using { cuid, managed } from '@sap/cds/common';
using { helpdesk.Priority, helpdesk.Status } from './common';

// A type of problem, like Hardware or Network
entity Categories {
  key code : String(20) @title: 'Category';
      name : String(60) @title: 'Category';
}

// A support ticket raised by an employee
entity Tickets : cuid, managed {
  title       : String(111)  @title: 'Title' @mandatory;
  description : String(1000) @title: 'Description';
  @assert.target
  category    : Association to Categories @title: 'Category';
  @assert.range
  priority    : Priority @title: 'Priority' default 'Medium';
  @assert.range
  status      : Status   @title: 'Status'   default 'New';
  assignedTo  : String(100)  @title: 'Assigned to';
  comments    : Composition of many Comments on comments.ticket = $self;
}

// A note added to a ticket
entity Comments : cuid, managed {
  ticket : Association to Tickets;
  text   : String(500) @title: 'Comment';
  author : String(100) @title: 'Author';
}
```

**What changed, line by line**

| Code | Meaning |
| --- | --- |
| `key code : String(20) @title: 'Category';` | The label of the category code |
| `name : String(60) @title: 'Category';` | The label of the category name. Same word: the agent doesn't care which column it is |
| `title : String(111) @title: 'Title' @mandatory;` | A field can have several annotations, one after the other |
| `category : Association to Categories @title: 'Category';` | The label of the association. CAP copies it to the column `category_code`, so the list shows **Category** |
| `priority : Priority @title: 'Priority' default 'Medium';` | The annotation comes before `default` |
| `assignedTo : String(100) @title: 'Assigned to';` | A label may have spaces. The field name can't |
| `text`, `author` in Comments | **Comment** and **Author**, for the comments table |

### The proof

Save. Wait for `cds watch` to restart. Refresh the browser.

**Expected result:**

- Headers: **Title**, **Category**, **Priority**, **Status**, **Assigned to**, **Created On**.
- Filters: **Status**, **Priority**, **Category**.
- Open a ticket: the Details form uses the same labels, and the comments table says **Comment**, **Author**, **Added on**. We changed one file, and three screens changed.

### Behind the scenes

Send request 7 (`$metadata`) again and search for `Tickets/priority`:

```xml
<Annotations Target="TicketService.Tickets/priority">
  <Annotation Term="Common.Label" String="Priority"/>
  <Annotation Term="Validation.AllowedValues">
```

`@title` in CDS became `Common.Label` in `$metadata`, the same note CAP wrote for Created On. Same idea as Step 6.

**Your turn (3 minutes):** change the label of `assignedTo` to **Agent**. Where does it change?

**Common errors**

| You see | Fix |
| --- | --- |
| A header still shows the technical name | A `Label : '...'` line is in `annotations.cds` for that field. It wins over `@title`. Delete it |
| `cds watch` shows a syntax error | `@title` must come before `@mandatory` and `default`, and the text needs single quotes |
| Nothing changes | `cds watch` didn't restart, or the browser kept the old `$metadata`. Check the terminal, then Ctrl+Shift+R |

## Concept 6: Colours

### The pain

The agent says: *"Twenty tickets, all in the same grey. Which ones are urgent? Which ones has nobody started?"*

### The concept

- Fiori colours a value with a number called **criticality**: **1 = red, 2 = orange, 3 = green, 0 = grey**.
- Our data has words like `High` and `New`, not numbers. So we add a **calculated field** to the model: a field worked out on every read, never stored.
- Then the column says which number to use: **`Criticality`** next to `Value`.
- Two files again: the numbers are facts about the data (`schema.cds`), the colours are part of the screen (`annotations.cds`).

### The fix, part 1: `db/schema.cds`

Replace the whole file with:

```cds
namespace helpdesk;

using { cuid, managed } from '@sap/cds/common';
using { helpdesk.Priority, helpdesk.Status } from './common';

// A type of problem, like Hardware or Network
entity Categories {
  key code : String(20) @title: 'Category';
      name : String(60) @title: 'Category';
}

// A support ticket raised by an employee
entity Tickets : cuid, managed {
  title       : String(111)  @title: 'Title' @mandatory;
  description : String(1000) @title: 'Description';
  @assert.target
  category    : Association to Categories @title: 'Category';
  @assert.range
  priority    : Priority @title: 'Priority' default 'Medium';
  @assert.range
  status      : Status   @title: 'Status'   default 'New';
  assignedTo  : String(100)  @title: 'Assigned to';
  comments    : Composition of many Comments on comments.ticket = $self;

  // Colors for the Fiori app: 1 = red, 2 = orange, 3 = green
  priorityCriticality : Integer = (priority = 'High' ? 1 : (priority = 'Medium' ? 2 : 3));
  statusCriticality   : Integer = (status = 'New' ? 1 : (status = 'In Progress' ? 2 : 3));
}

// A note added to a ticket
entity Comments : cuid, managed {
  ticket : Association to Tickets;
  text   : String(500) @title: 'Comment';
  author : String(100) @title: 'Author';
}
```

**What changed, line by line**

| Code | Meaning |
| --- | --- |
| `priorityCriticality : Integer = (...)` | A **calculated field**. `?` and `:` mean "if, then, else": High gives 1, Medium gives 2, anything else gives 3 |
| `statusCriticality : Integer = (...)` | The same for status: New is 1, In Progress is 2, Resolved is 3 |
| `// Colors for the Fiori app ...` | A comment, so the next developer knows what the numbers are for |

Calculated fields have no column in the database, so the CSV files don't change.

### The fix, part 2: `app/tickets/annotations.cds`

Replace the whole file with:

```cds
using TicketService as service from '../../srv/ticket-service';

annotate service.Tickets with @(

  // Filters in the filter bar
  UI.SelectionFields: [ status, priority, category_code ],

  // Columns of the list page
  UI.LineItem: [
    { Value: title },
    { Value: category_code },
    { Value: priority, Criticality: priorityCriticality },
    { Value: status,   Criticality: statusCriticality },
    { Value: assignedTo },
    { Value: createdAt }
  ],

  // Header of the object page
  UI.HeaderInfo: {
    TypeName      : 'Ticket',
    TypeNamePlural: 'Tickets',
    Title         : { Value: title },
    Description   : { Value: assignedTo }
  },

  // Fields of the Details section
  UI.FieldGroup #Details: { Data: [
    { Value: title },
    { Value: category_code },
    { Value: priority, Criticality: priorityCriticality },
    { Value: status,   Criticality: statusCriticality },
    { Value: assignedTo },
    { Value: description }
  ]},

  // Sections of the object page: a form and a table
  UI.Facets: [
    { $Type: 'UI.ReferenceFacet', ID: 'Details',  Label: 'Details',  Target: '@UI.FieldGroup#Details' },
    { $Type: 'UI.ReferenceFacet', ID: 'Comments', Label: 'Comments', Target: 'comments/@UI.LineItem' }
  ]
);

// Columns of the comments table on the object page
annotate service.Comments with @(UI.LineItem: [
  { Value: text },
  { Value: author },
  { Value: createdAt, Label: 'Added on' }
]);
```

**What changed, line by line**

| Code | Meaning |
| --- | --- |
| `{ Value: priority, Criticality: priorityCriticality },` in `UI.LineItem` | Show the priority, and colour it with the number from the calculated field |
| `{ Value: status, Criticality: statusCriticality },` in `UI.LineItem` | The same for status |
| The same two lines in `UI.FieldGroup #Details` | The colours show on the object page too |

### The proof

Save both files. Wait for `cds watch` to restart. Refresh the browser.

**Expected result:**

- **High** priority in red, **Medium** in orange, **Low** in green.
- **New** in red, **In Progress** in orange, **Resolved** in green.
- Open a ticket: the Details form shows the same colours.

Prove the numbers over HTTP. Add and send:

```http
### 7a. The colour numbers
GET {{svc}}/Tickets?$select=title,priority,priorityCriticality,status,statusCriticality&$top=3
```

**Expected result** (tested with cds 10.2.2):

| title | priority | priorityCriticality | status | statusCriticality |
| --- | --- | --- | --- | --- |
| Laptop does not start | High | 1 | New | 1 |
| Cannot log in to SAP GUI | High | 1 | In Progress | 2 |
| Wi-Fi drops every hour | Medium | 2 | In Progress | 2 |

**Your turn (3 minutes):** make Resolved grey instead of green.

**Common errors**

| You see | Fix |
| --- | --- |
| No colours | `Criticality` points to a field that isn't in the service, or `schema.cds` wasn't saved |
| Everything is green | The text in the calculation doesn't match the data. Status is `'In Progress'`, with a space and a capital P |
| `priorityCriticality` is missing in the answer | `schema.cds` wasn't saved, or `cds watch` didn't restart |

---

# Answers to "Your turn"

Try each one yourself first.

- **Concept 5: Labels:** the column and the form field. Add `assignedTo` as a filter, and the filter says Agent too. One line, every screen.
- **Concept 6: Colours:** in `statusCriticality`, change the last `3` to `0`.
