# Fiori class, Part 6 of 7: Value help and draft (Concepts 7 and 8)

## Concept 7: Value help and readable values

### The pain

The agent says: *"The category column says HARDWARE and SAP. I want to read Hardware and SAP system. And in the filter I had to type SAP exactly. Give me a list to pick from."*

### The concept

- A **value help** is the list of allowed choices for a field. **`Common.ValueList`** says where the choices come from. The generator wrote one in Part B, and we deleted it in Concept 1. Now we write our own.
- **`Common.Text`** shows a readable text next to, or instead of, a code.
- **`Common.TextArrangement`** says how: `#TextOnly` (name only), `#TextFirst` ("SAP system (SAP)"), `#TextLast`, `#TextSeparate`.
- **`Common.ValueListWithFixedValues: true`** shows the choices as a simple **dropdown**, not a search dialog. Use it only for short lists.
- **`UI.MultiLineText`** gives a field a big text box instead of one line.

Recap: two ways to give a field a fixed list of values.

| Way | Where the values live | Example today |
| --- | --- | --- |
| An **enum** type | In the code (`common.cds`) | Priority, Status |
| An entity plus a **value help** | In the data (a table) | Category |

### The fix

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

// Show the category name instead of its code, picked from a dropdown
annotate service.Tickets with {
  category @Common: {
    Text                    : category.name,
    TextArrangement         : #TextOnly,
    ValueListWithFixedValues: true,
    ValueList: {
      CollectionPath: 'Categories',
      Parameters    : [
        { $Type: 'Common.ValueListParameterInOut', LocalDataProperty: category_code, ValueListProperty: 'code' },
        { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'name' }
      ]
    }
  };
  description @UI.MultiLineText;
};
```

Only the last block is new.

**What changed, line by line**

| Code | Meaning |
| --- | --- |
| `annotate service.Tickets with { ... };` | Notes on single fields of Tickets. `{ }` after `with` annotates **fields**, `@( )` annotates the **entity** |
| `category @Common: { ... };` | Several `@Common` annotations on `category` at once |
| `Text: category.name` | Show the name of the linked category. `category.name` follows the association, like a path in Class 3 |
| `TextArrangement: #TextOnly` | Show only the name, hide the code |
| `ValueListWithFixedValues: true` | A dropdown instead of a search dialog |
| `ValueList: { CollectionPath: 'Categories', ... }` | The choices come from the entity set `Categories` of our service |
| `ValueListParameterInOut ... 'code'` | When the agent picks a row, its `code` goes into `category_code`. "InOut" because it also works the other way: the current code selects the right row |
| `ValueListParameterDisplayOnly ... 'name'` | Show the `name` in the list of choices, but don't copy it anywhere |
| `description @UI.MultiLineText;` | A big text box for the description. You see it in Concept 8, when the page can be edited |

We annotate `category`, the association, but the list shows `category_code`. CAP copies the notes from the association to its key column, so both work.

### The proof

Save. Refresh.

**Expected result:**

- The Category column says **Hardware**, **SAP system**, **Network**, **Access and passwords**, **Software**.
- The Category filter is a dropdown with 5 names. Pick **SAP system** and press Go: 4 tickets. Nobody types SAP any more.
- On the object page, Category shows the name.

Try `#TextFirst` instead of `#TextOnly`, save, refresh: "SAP system (SAP)". Then switch back.

**Common errors**

| You see | Fix |
| --- | --- |
| The column still shows codes | `Text` is on the wrong field, or there are two blocks for `category`. Keep only one |
| `Text: category.name` gives an error | It's a path through the association. The association must be called `category` in `schema.cds` |
| The filter opens a dialog, not a dropdown | `ValueListWithFixedValues: true` is missing or misspelled |
| An empty dropdown | `CollectionPath` must be the entity set's name in the service, in quotes: `'Categories'` |

## Concept 8: Draft, create and edit

### The pain

The agent says: *"A new ticket just came in by phone. Where is the Create button? And how do I change the status of a ticket?"*

There is none. The app is read-only.

### The concept

- Fiori elements apps for OData V4 change data through **drafts**.
- A **draft** is a private working copy. Press **Edit**, and CAP copies the ticket into a draft. Every change is saved to the draft right away, so nothing is lost if the browser closes.
- **Save** copies the draft back to the real ticket. **Discard** throws the draft away.
- One annotation turns it all on: **`@odata.draft.enabled`**. CAP builds the draft tables and the actions for you.
- In the data, `IsActiveEntity` tells them apart: **`true`** is the real ticket, **`false`** is the draft.

### The fix

Replace the whole of `app/tickets/annotations.cds` with:

```cds
using TicketService as service from '../../srv/ticket-service';

// Draft: Create, Edit, Save and Discard
annotate service.Tickets with @odata.draft.enabled;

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

// Show the category name instead of its code, picked from a dropdown
annotate service.Tickets with {
  category @Common: {
    Text                    : category.name,
    TextArrangement         : #TextOnly,
    ValueListWithFixedValues: true,
    ValueList: {
      CollectionPath: 'Categories',
      Parameters    : [
        { $Type: 'Common.ValueListParameterInOut', LocalDataProperty: category_code, ValueListProperty: 'code' },
        { $Type: 'Common.ValueListParameterDisplayOnly', ValueListProperty: 'name' }
      ]
    }
  };
  description @UI.MultiLineText;
};
```

One thing is new, the draft line right under `using`:

```cds
// Draft: Create, Edit, Save and Discard
annotate service.Tickets with @odata.draft.enabled;
```

| Code | Meaning |
| --- | --- |
| `annotate service.Tickets with @odata.draft.enabled;` | Tickets in TicketService use drafts. Comments come along: they are a **composition** of Tickets, so they are part of the same draft |

Remember `{ Value: title }` in the Details form from Step 4b? Now it pays off: it's the box where a new ticket gets its title.

Try it: to see why, delete `{ Value: title },` from the form, press **Create**, and press **Create** again on the empty ticket: **Provide the missing value**, and no box to type in. Put the line back.

### The proof in the app

Save. Refresh.

**Expected result:**

1. A **Create** button above the table. Press it: an empty ticket opens, ready to type.
2. **Priority** already says Medium and **Status** says New. That's `default` from `schema.cds`.
3. **Category** is a dropdown of 5 names. **Description** is a big text box. That's Concept 7.
4. **Title** has a red star: `@mandatory`. Leave it empty and press **Create**: an error on Title.
5. Type a title, press **Create**. Back on the list, press Go: 21 tickets.
6. Open any ticket, press **Edit**, change the status, press **Discard** and confirm. The old status is back.
7. In edit mode, the Comments section has its own **Create** button to add a comment.

On a new ticket, the save button may say **Create** instead of **Save**. That's the standard word for a new record.

### The proof over HTTP

Add these requests to `test.http`. Send them one at a time, and paste the ID from the answer of 8 into 9 and 10.

```http
### 8. Create a draft (not a real ticket yet)
POST {{svc}}/Tickets
Content-Type: application/json

{ "title": "Printer on floor 2 is jammed", "category_code": "HARDWARE", "priority": "Low" }

### 9. Change the draft (replace PASTE-ID with the ID from 8)
PATCH {{svc}}/Tickets(ID=PASTE-ID,IsActiveEntity=false)
Content-Type: application/json

{ "assignedTo": "Ravi Kumar" }

### 10. Save the draft as a real ticket
POST {{svc}}/Tickets(ID=PASTE-ID,IsActiveEntity=false)/TicketService.draftActivate
Content-Type: application/json

{}

### 11. Count the real tickets
GET {{svc}}/Tickets/$count
```

**Expected results** (tested with cds 10.2.2)

| Request | Status | What you see |
| --- | --- | --- |
| 8 | 201 | The new draft, with `"status": "New"` and `"priorityCriticality": 3` |
| 9 | 200 | The draft, now with `"assignedTo": "Ravi Kumar"` |
| 10 | 201 | The real ticket |
| 11 | 200 | `21` |

**One surprise:** send request 5 again (priority Urgent). With draft, it now **succeeds**: it creates a draft. The check runs when the draft is saved. Activate that draft and you get `Enter one of the allowed values: High, Medium, Low.` A draft may be unfinished. The rules apply on Save.

Same for a draft with no title. Activating it gives:

```json
{"error":{"message":"Provide the missing value.","code":"ASSERT_MANDATORY","target":"in/title"}}
```

Requests 1 to 4 still work as before.

**Common errors**

| You see | Fix |
| --- | --- |
| No Create or Edit button | The draft line is missing, or it says `helpdesk.Tickets` instead of `service.Tickets`. Save, then Ctrl+Shift+R |
| Create says **Provide the missing value**, but there is no Title box | `{ Value: title }` is missing from `UI.FieldGroup #Details`. Add it, save, refresh, Discard Draft and start again |
| `Key "IsActiveEntity" is not a key of entity "TicketService.Tickets"` | The browser asks for a draft, but the draft line is gone from the running `annotations.cds`. Put it back, save, open `/tickets/index.html` with nothing after `#`, then Ctrl+Shift+R |
| A ticket you created is gone | `cds watch` restarted. The in-memory database loads the CSV files again on every restart |
| `PATCH` returns 404 | The ID wasn't pasted, or `IsActiveEntity=false` is missing |
| Activating returns `ASSERT_MANDATORY` | The draft has no title. Send a PATCH with a title first |
| A message that the ticket is locked or being edited | Another tab is editing the same ticket. Discard in that tab |

# Recap

| Concept | What we wrote | What it gives the agent |
| --- | --- | --- |
| 1 | An empty file, then `using ... as service` | A clean start. The data stays, the screen is ours to describe |
| 2 | `UI.LineItem` | Columns of a table |
| 3 | `UI.SelectionFields` | Filters on the list page |
| 4 | `UI.HeaderInfo` | The header of the object page |
| 4 | `UI.FieldGroup` | A form |
| 4 | `UI.Facets` | The sections of the object page |
| 5 | `@title` (in `schema.cds`) | Labels on every screen, written once |
| 6 | A calculated field (in `schema.cds`) and `Criticality` | Red, orange, green |
| 7 | `Common.Text`, `Common.ValueList`, fixed values | Readable names and dropdowns |
| 8 | `@odata.draft.enabled` | Create, Edit, Save, Discard |
| Bonus 9 | `before('SAVE')` and `req.error` in `ticket-service.js` | Your own rules, with the right box turned red |
| Bonus 10 | Value-list entities and `Common.ValueList` | Dropdowns for Priority and Status |

The one sentence to remember: **Fiori elements draws the screen from `$metadata`, and annotations are how we tell it what to draw.**
