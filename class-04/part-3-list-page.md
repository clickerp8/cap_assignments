# Fiori class, Part 3 of 7: The list page (Concepts 1 to 3)

# Part C: Build the screen one annotation at a time

From here on, keep `cds watch` running. After each change: **save the file, then refresh the browser**. When you save `schema.cds`, wait for `cds watch` to restart first. If a change doesn't show, press Ctrl+Shift+R.

The plan: we empty the file the generator wrote, and write `annotations.cds` ourselves, a few lines at a time. After every step we look at the screen and see what those lines did.

| Concept | What we write | What changes on the screen |
| --- | --- | --- |
| 1 | An empty file, then the `using` line | Nothing to see: what Fiori draws with no annotations |
| 2 | `UI.LineItem` | The columns of the list |
| 3 | `UI.SelectionFields` | The filters |
| 4 | `UI.HeaderInfo`, `UI.FieldGroup`, `UI.Facets` | The object page: header, form, comments |
| 5 | `@title` in `schema.cds` | Labels on every screen |
| 6 | Calculated fields and `Criticality` | Red, orange, green |
| 7 | `Common.Text`, `Common.ValueList` | Category names and a dropdown |
| 8 | `@odata.draft.enabled` | Create, Edit, Save, Discard |

## Concept 1: Start from an empty file

### The pain

Open `app/tickets/annotations.cds` from Part B. The generator wrote about 90 lines. Which line draws which part of the screen? We didn't write them, so we can't say. And code you can't explain, you can't change.

The fastest way to find out: delete everything, then add it back one piece at a time.

### Step 1a: Empty the file

Open `app/tickets/annotations.cds`. Select everything (Ctrl+A), delete it, and save. The file is now empty.

`app/services.cds` still has its one line, `using from './tickets/annotations';`. It now pulls in an empty file. That's allowed: an empty file is a valid CDS file.

### The proof

Refresh the browser.

**Expected result:**

- The terminal shows no error. `cds watch` restarts as normal.
- The app still opens, with the title **Helpdesk Tickets**.
- The filter bar has only **Search**.
- The table has **no columns**. Press **Go**: nothing useful to see.

**Think:** are the tickets gone?

No. Open a new browser tab at `http://localhost:4004/odata/v4/ticket/Tickets`, or send request 1 from Step 5: all 20 tickets are there. The data comes from the **service**. Annotations only decide **how the screen shows it**. We just deleted the "how".

### Behind the scenes

Send request 7 (`$metadata`) and search for `LineItem`: **not found**. The notes that drew the table are gone.

Search for `Tickets/createdAt` instead:

```xml
<Annotations Target="TicketService.Tickets/createdAt">
  ...
  <Annotation Term="Common.Label" String="Created On"/>
```

Some notes are still there. CAP writes these by itself for the fields of `managed`. Remember this one for Concept 5.

### Step 1b: Import the service

Type this one line into the empty file:

```cds
using TicketService as service from '../../srv/ticket-service';
```

**What this line does**

| Part | Meaning |
| --- | --- |
| `using` | Bring in names from another file. Like `import` in JavaScript |
| `TicketService` | The name of our service, as written in `srv/ticket-service.cds` |
| `as service` | A short name for it in this file. From now on we write `service.Tickets` |
| `from '../../srv/ticket-service'` | Where that file is. `../../` goes up from `app/tickets` to the project folder. No `.cds` at the end |
| `;` | The end of the statement |

### The proof

Save. Refresh.

**Expected result:** nothing changes on the screen. `using` draws nothing. It only gives us the name `service`, so the next lines can say which entity they are about.

**Try a mistake (2 minutes):** delete one `../` and save. The terminal says (tested with cds 10.2.2):

```text
[ERROR] app/tickets/annotations.cds:1:37-60: Can't find local module '../srv/ticket-service'
```

The path is wrong: from `app/tickets`, one `../` only reaches `app`. Put it back and save.

## Concept 2: Columns with `UI.LineItem`

### The pain

The agent says: *"I see a table with no columns. Show me my tickets. The title first."*

### The concept

- An **annotation** is a note on the model that tells the screen how to show it. It starts with `@`. `@mandatory` is one you already know.
- **`annotate`** adds notes to something that already exists, from another file. `srv/ticket-service.cds` doesn't change.
- **`UI.LineItem`** is the list of **columns** of a table, in order. Each entry is one column.

### Step 2a: One column

Replace the whole of `app/tickets/annotations.cds` with:

```cds
using TicketService as service from '../../srv/ticket-service';

annotate service.Tickets with @(

  // Columns of the list page
  UI.LineItem: [
    { Value: title }
  ]
);
```

**What this code does**

| Code | Meaning |
| --- | --- |
| `annotate service.Tickets with @( ... );` | Add notes to the Tickets of our service. Everything between `@(` and `)` is a note on the entity |
| `// Columns of the list page` | A comment, for people. CDS ignores it |
| `UI.LineItem: [ ... ]` | `UI` is the group of annotations for screens, `LineItem` is the name of this one. `[ ]` is a list |
| `{ Value: title }` | One column that shows the field `title` |

`{ Value: title }` is short for `{ $Type: 'UI.DataField', Value: title }`. A **data field** means "show the value of a field". It's the default, so we leave `$Type` out. The generator wrote it out in full.

### The proof

Save. Refresh. Press **Go**.

**Expected result:** one column, with the header **title**, and 20 rows.

### Step 2b: Six columns

Replace the whole file with:

```cds
using TicketService as service from '../../srv/ticket-service';

annotate service.Tickets with @(

  // Columns of the list page
  UI.LineItem: [
    { Value: title },
    { Value: category_code },
    { Value: priority },
    { Value: status },
    { Value: assignedTo },
    { Value: createdAt }
  ]
);
```

**What changed, line by line**

| Code | Meaning |
| --- | --- |
| `{ Value: category_code },` | The category. `category` is an association, and CAP stores its key in a column called `category_code`. The list shows that column |
| `{ Value: priority },` and `{ Value: status },` | Priority and status |
| `{ Value: assignedTo },` | The agent working on the ticket |
| `{ Value: createdAt }` | When the ticket was raised. `createdAt` comes from `managed` |
| `,` at the end of each line | Separates the entries. The last entry has none |

The order in the list is the order on the screen. `description` is left out on purpose: it's too long for a table.

### The proof

Save. Refresh. Press **Go**.

**Expected result:** six columns, in this order: **title**, **category\_code**, **priority**, **status**, **assignedTo**, **Created On**.

**Think:** five headers are technical names. One looks good: Created On. Why that one?

Keep the question. Concept 5 answers it.

### Behind the scenes

Send request 7 (`$metadata`) again and search for `LineItem`:

```xml
<Annotations Target="TicketService.Tickets">
  <Annotation Term="UI.LineItem">
    <Collection>
      <Record Type="UI.DataField">
        <PropertyValue Property="Value" Path="title"/>
      </Record>
      <Record Type="UI.DataField">
        <PropertyValue Property="Value" Path="category_code"/>
      </Record>
      ...
```

Our six lines travel to the browser **inside `$metadata`**, and `UI.DataField` is written out in full. The app reads them and draws the columns. No JavaScript, no HTML.

Open the browser's developer tools (F12), tab **Network**, and press **Go**. You see a `$batch` request: the batch from Class 3. Fiori elements packs its reads into one batch.

**Your turn (3 minutes):**

1. Add `{ Value: description }` as the last column. Save, refresh: the long texts make every row tall. Now remove it again.
2. Move `status` up to be the second column.

**Common errors**

| You see | Fix |
| --- | --- |
| A column is empty or missing, and the terminal shows no error | A typo in the field name. CDS doesn't check it: `{ Value: titel }` goes into `$metadata` as it is. The name must match the service exactly: `category_code`, not `categoryCode` |
| `[ERROR] ... Mismatched '{', expecting ',', ']'` | A missing comma between two entries |
| `[WARNING] ... Artifact "service" has not been found` and no columns | The `using` line is missing. Without it, the whole `annotate` is ignored, with only a warning |
| The table is empty when the page opens | Normal for a list page with filters. Press Go |

## Concept 3: Filters with `UI.SelectionFields`

### The pain

The agent says: *"Twenty tickets fit on one screen. Two thousand won't. Let me filter by status, priority and category."*

### The concept

- **`UI.SelectionFields`** is the list of **filters** in the filter bar, in order.
- It lists **field names only**, with no `{ Value: }` around them. A filter is just a field.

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
    { Value: priority },
    { Value: status },
    { Value: assignedTo },
    { Value: createdAt }
  ]
);
```

**What changed, line by line**

| Code | Meaning |
| --- | --- |
| `// Filters in the filter bar` | A comment |
| `UI.SelectionFields: [ status, priority, category_code ],` | Three filters, in this order. The comma after `]` separates it from `UI.LineItem`: both are notes inside the same `@( ... )` |

`UI.LineItem` didn't change. We put the filters first because they sit above the table on the screen. The order of the annotations in the file doesn't matter to Fiori.

### The proof

Save. Refresh.

**Expected result:**

- Three new filters next to Search: **status**, **priority** and **category\_code**.
- Type **New** in the status filter and press Go: 9 tickets.
- Clear it, type **SAP** in the category filter and press Go: 4 tickets.

**Think:** what's annoying about the category filter?

You must know the codes and type them exactly: SAP, HARDWARE, NETWORK. Keep that pain for Concept 7.

### Behind the scenes

Send request 7 again and search for `SelectionFields`:

```xml
<Annotation Term="UI.SelectionFields">
  <Collection>
    <PropertyPath>status</PropertyPath>
    <PropertyPath>priority</PropertyPath>
    <PropertyPath>category_code</PropertyPath>
  </Collection>
</Annotation>
```

A filter is a `PropertyPath`: just the name of a field. A column was a whole `Record`, because a column can carry more, like a label or a colour.

**Your turn (2 minutes):** add `assignedTo` as a fourth filter.

**Common errors**

| You see | Fix |
| --- | --- |
| A filter is missing or doesn't work | `{ Value: status }` instead of `status`. CDS accepts it but writes an empty `<Record/>`. Filters take plain field names |
| `[ERROR] ... Mismatched ...` after `]` | The comma between `UI.SelectionFields: [ ... ]` and `UI.LineItem` is missing |
| Fewer tickets than expected after Go | Another filter is still set. Clear it. Values must match the data exactly: `In Progress`, with a space |

---

# Answers to "Your turn"

Try each one yourself first.

- **Concept 2: Columns with `UI.LineItem`, question 2:** move the line `{ Value: status },` under `{ Value: title },`.
- **Concept 3: Filters with `UI.SelectionFields`:** `UI.SelectionFields: [ status, priority, category_code, assignedTo ],`.
