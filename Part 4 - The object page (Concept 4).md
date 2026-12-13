# Fiori class, Part 4 of 7: The object page (Concept 4)

## Concept 4: The object page

### The pain

Click **Cannot log in to SAP GUI**. The object page opens, but there is almost nothing on it: no form, no sections. The agent says: *"I opened a ticket. Where is the ticket?"*

### The concept

The object page reads three annotations:

- **`UI.HeaderInfo`**: the **header** at the top. What kind of thing this is, and its title.
- **`UI.FieldGroup`**: a **group of fields**, shown as a form. A qualifier like `#Details` gives it a name, so one entity can have several groups.
- **`UI.Facets`**: the **sections** of the page, in order. Each section points to something to show: a field group (a form), or another entity's `UI.LineItem` (a table).

We add them in three steps, and look at the page after each one.

### Step 4a: The header

Replace the whole of `app/tickets/annotations.cds` with:

```cds
using TicketService as service from '../../srv/ticket-service';

annotate service.Tickets with @(

  // Filters in the filter bar
  UI.SelectionFields: [ status, priority, category_code ],

  // Columns of the list page
  UI.LineItem: [
    { Value: title },
    { Value: category_code },
    { Value: priority },
    { Value: status },
    { Value: assignedTo },
    { Value: createdAt }
  ],

  // Header of the object page
  UI.HeaderInfo: {
    TypeName      : 'Ticket',
    TypeNamePlural: 'Tickets',
    Title         : { Value: title },
    Description   : { Value: assignedTo }
  }
);
```

**What changed, line by line**

| Code | Meaning |
| --- | --- |
| `UI.HeaderInfo: { ... }` | The header of the object page. `{ }` because it's one thing with several parts, not a list |
| `TypeName: 'Ticket'` | What one record is called. Shown above the title |
| `TypeNamePlural: 'Tickets'` | What many are called. Used on the list page |
| `Title: { Value: title }` | The big text at the top: the ticket's title |
| `Description: { Value: assignedTo }` | The smaller text under it: who works on the ticket |
| `,` after `UI.LineItem: [ ... ]` | A new note in the same `@( ... )` needs a comma before it |

### The proof

Save. Refresh.

**Expected result:**

- On the list page, the table title says **Tickets (20)**. That's `TypeNamePlural`.
- Open **Cannot log in to SAP GUI**. At the top: **Ticket**, then **Cannot log in to SAP GUI** in large text, then **Anita Rao**.
- Below the header, still nothing.

### Step 4b: The Details form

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
    { Value: priority },
    { Value: status },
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
    { Value: priority },
    { Value: status },
    { Value: assignedTo },
    { Value: description }
  ]},

  // Sections of the object page
  UI.Facets: [
    { $Type: 'UI.ReferenceFacet', ID: 'Details', Label: 'Details', Target: '@UI.FieldGroup#Details' }
  ]
);
```

**What changed, line by line**

| Code | Meaning |
| --- | --- |
| `UI.FieldGroup #Details: { Data: [ ... ] }` | A form called `Details`. `#Details` is the **qualifier**, its name. `Data` is the list of fields, written like the columns of `UI.LineItem` |
| `{ Value: title },` | The title is in the form too. See below |
| `{ Value: description }` | The description fits in a form, so here it's back |
| `UI.Facets: [ ... ]` | The sections of the page, in order. One section for now |
| `$Type: 'UI.ReferenceFacet'` | "This section shows another annotation" |
| `ID: 'Details'` | A name for the section. It must be unique on the page |
| `Label: 'Details'` | The section's title on the screen |
| `Target: '@UI.FieldGroup#Details'` | Which annotation the section shows: our form. No space around `#` |

**Why the title is in the form, when the header shows it:** the header can't be edited. The generator wrote `"editableHeaderContent": false` in `manifest.json`. In Concept 8 we create tickets, and a new ticket needs a box to type its title in. This line is that box.

### The proof

Save. Refresh. Open **Cannot log in to SAP GUI** again.

**Expected result:** a section **Details** with six fields: **title**, **category\_code**, **priority**, **status**, **assignedTo**, **description**. The labels are still technical names. Concept 5 fixes them everywhere at once.

### Step 4c: The comments

The agent says: *"Anita wrote two comments on this ticket. Where are they?"*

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
    { Value: priority },
    { Value: status },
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
    { Value: priority },
    { Value: status },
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
| `{ ..., ID: 'Comments', Label: 'Comments', Target: 'comments/@UI.LineItem' }` | Section 2, a table. "Follow the composition `comments`, and use the columns of Comments" |
| `,` at the end of the Details facet | Two sections now, so a comma between them |
| `annotate service.Comments with @(UI.LineItem: [ ... ]);` | A second `annotate`, this time for **Comments**: the columns of the comments table. Without it, section 2 has no columns |
| `{ Value: createdAt, Label: 'Added on' }` | A `Label` written here wins over the standard **Created On**, for this one table |

### The proof

Save. Refresh. Open **Cannot log in to SAP GUI**.

**Expected result:**

- Two sections, with links at the top of the page: **Details** and **Comments**.
- Comments shows 2 rows by Anita Rao: "User is locked after 3 wrong passwords..." and "Unlocked. Waiting for the user to confirm." The headers are **text**, **author** and **Added on**.
- Open **Laptop does not start**: the Comments table is empty. Only 3 tickets have comments.

**Your turn (5 minutes):**

1. Show the category under the title instead of the agent.
2. Add a third section, **Admin**, with `createdBy`, `createdAt`, `modifiedBy`, `modifiedAt`.

**Common errors**

| You see | Fix |
| --- | --- |
| A section is missing or empty | `Target` must match exactly: `'@UI.FieldGroup#Details'`, no space around `#` |
| The Comments section has no columns | The `annotate service.Comments` block is missing, or it says `helpdesk.Comments` instead of `service.Comments` |
| The header shows no title | `Title` needs the form `{ Value: title }`, not just `title` |
| Two sections with the same name, or an error | Two facets have the same `ID` |

---

# Answers to "Your turn"

Try each one yourself first.

- **Concept 4: The object page, question 1:** `Description: { Value: category_code }`.
- **Concept 4: The object page, question 2:** a new `UI.FieldGroup #Admin` with the four fields, and a third entry in `UI.Facets` with `ID: 'Admin'`, `Label: 'Admin'`, `Target: '@UI.FieldGroup#Admin'`.
