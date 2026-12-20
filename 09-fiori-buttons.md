# Class 6, Topic 9: Buttons in Fiori, Submit, Approve, Reject

[← Topic 8: A function, remainingLimit()](08-function-remaining-limit.md) · [All topics](README.md) · [Next: Topic 10: Show a button only when it makes sense →](10-buttons-when-they-make-sense.md)

**New terms**
- **`UI.DataFieldForAction`:** an annotation entry that tells Fiori "show a **button** for this action here".
- **`UI.Identification`:** the list of fields and buttons for the **header** of the object page. Action buttons in it appear at the top right.
- **`@UI.MultiLineText`:** shows a text field as a big box with several lines, not a single line.

---

## 9.1 The pain

Open the Fiori preview: go to `http://localhost:4004`, then click **Fiori preview** next to `Claims`. Wait until the list loads.

Our three actions work in `test.http`, but Arjun is a manager, not a developer. In Fiori there is **no Approve button**. The only way is the API. Today's goal: three buttons, no JavaScript.

> Fiori elements builds the screen from **annotations**. To get a button, we describe it in an annotation. CAP sends it to Fiori in `$metadata`.

## 9.2 Buttons on the list page: `srv/annotations.cds`

Find `UI.LineItem` for `Claims`. Add three entries at the **end** of the list, after `{ Value: submittedAt }`:

```cds
    { Value: submittedAt },
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.submit',  Label: 'Submit'  },
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.approve', Label: 'Approve' },
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.reject',  Label: 'Reject'  }
  ],
```

- `$Type: 'UI.DataFieldForAction'`: this entry is a **button**, not a column.
- `Action: 'ClaimService.approve'`: the action, with the **service name in front**. In annotations the long name is required.
- `Label`: the text on the button.

Save. Reload the Fiori preview (F5). Above the table, next to **Delete**, you now see **Submit**, **Approve** and **Reject**. They are grey until you tick a row: a bound action needs a claim.

## 9.3 Buttons on the object page

The same three buttons go into a new `UI.Identification` block. Add it **after** the `UI.LineItem` block (before `UI.FieldGroup #Main`):

```cds
  UI.Identification: [
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.submit',  Label: 'Submit'  },
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.approve', Label: 'Approve' },
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.reject',  Label: 'Reject'  }
  ],
```

And show the reject reason on the object page. Add a label at the top, in the field titles block:

```cds
  rejectReason @title: 'Reject Reason';
```

and add it to `UI.FieldGroup #Main`, after `submittedAt`:

```cds
    { Value: submittedAt },
    { Value: rejectReason }
```

## 9.4 A nice popup for Reject

Fiori sees that `reject` has a parameter, so it opens a popup by itself. We only give the field a label and a big text box. Add at the end of **`srv/annotations.cds`**:

```cds
// the label and input box of the Reject popup
annotate ClaimService.Claims with actions {
  reject (
    reason @title: 'Reason' @UI.MultiLineText
  );
};
```

`with actions { … }` lets us annotate an action and its parameters, like we annotate fields.

**Full `srv/annotations.cds` after Topic 9:**

```cds
using { ClaimService } from './claim-service';

annotate ClaimService.Claims with {
  claimNo     @title: 'Claim No';
  title       @title: 'Title';
  employee    @title: 'Employee';
  status      @title: 'Status';
  submittedAt @title: 'Submitted At';
  total       @title: 'Total (INR)';
  rejectReason @title: 'Reject Reason';
};

annotate ClaimService.ClaimItems with {
  expenseDate @title: 'Date';
  category    @title: 'Category';
  description @title: 'Description';
  amount      @title: 'Amount (INR)';
};

annotate ClaimService.Claims with @(
  UI.HeaderInfo: {
    TypeName      : 'Claim',
    TypeNamePlural: 'Claims',
    Title         : { Value: title },
    Description   : { Value: claimNo }
  },
  UI.SelectionFields: [ status, employee_ID ],
  UI.LineItem: [
    { Value: claimNo },
    { Value: title },
    { Value: employee.name, Label: 'Employee' },
    { Value: status },
    { Value: total },
    { Value: submittedAt },
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.submit',  Label: 'Submit'  },
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.approve', Label: 'Approve' },
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.reject',  Label: 'Reject'  }
  ],
  UI.Identification: [
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.submit',  Label: 'Submit'  },
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.approve', Label: 'Approve' },
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.reject',  Label: 'Reject'  }
  ],
  UI.FieldGroup #Main: { Data: [
    { Value: title },
    { Value: employee_ID },
    { Value: status },
    { Value: total },
    { Value: submittedAt },
    { Value: rejectReason }
  ]},
  UI.Facets: [
    { $Type: 'UI.ReferenceFacet', Label: 'General', Target: '@UI.FieldGroup#Main' },
    { $Type: 'UI.ReferenceFacet', Label: 'Items',   Target: 'items/@UI.LineItem' }
  ]
);

annotate ClaimService.ClaimItems with @(
  UI.LineItem: [
    { Value: expenseDate },
    { Value: category_code, Label: 'Category' },
    { Value: description },
    { Value: amount }
  ]
);

// the label and input box of the Reject popup
annotate ClaimService.Claims with actions {
  reject (
    reason @title: 'Reason' @UI.MultiLineText
  );
};
```

## 9.5 Prove it

Save any file (fresh data) and reload the Fiori preview.

| Do this | You see |
| --- | --- |
| Tick **CLM-2026-002** (Submitted), click **Approve** | Status changes to `A` in the list (see `images/topic-09-list-approve.png`) |
| Tick **CLM-2026-005** (New), click **Approve** | Error popup: "Claim CLM-2026-005 is not submitted, so it cannot be approved" (`images/topic-09-list-error.png`) |
| Open **CLM-2026-006**, click **Submit** at the top right | Status `S`, Submitted At is filled, and the EMAIL appears in the `cds watch` terminal |
| On the same claim, click **Reject** | A popup with a big **Reason** box (`images/topic-09-reject-popup.png`) |
| Type a reason, click **Reject** in the popup | Status `R`, and the Reject Reason shows on the page (`images/topic-09-object-rejected.png`) |
| Reject with the box empty | The box turns red and the popup stays open. Fiori knows the reason is required from `not null` |
| Reject with "no" | "Please give a reason of at least 10 characters" |

> **Our error messages from `req.reject` show up in Fiori as they are.** The rules live in the service, so the API and the screen give the same answer. We wrote no UI code.

**Why does the page refresh by itself?** Our actions `return` the changed claim (`returns Claims` in the CDS). Fiori uses that answer to update the screen. We tested it with no extra refresh annotations ("side effects") and the page updated anyway.

## 9.6 What are side effects?

**Side effect (in Fiori):** a note in the annotations that says "when **this** happens, also **reload that**", because the server changed something the screen doesn't know about.

> Careful: same word, different meaning from Class 5. There, a side effect was "our code does something outside the data, such as an email". Here, it's about **refreshing the screen**.

**Why it's needed:** Fiori only knows what the server sends back. After an action, it gets the returned claim and redraws it. But if the action **also** changed something else, Fiori keeps showing the old value.

**Example where we would need it:** imagine `approve` also writes the approval date into **each item** of the claim. The action returns the claim header, so the header refreshes, but the **Items table** still shows the old dates. A side effect tells Fiori: "after `approve`, reload the items too":

```cds
annotate ClaimService.Claims with actions {
  @Common.SideEffects: { TargetEntities: ['in/items'] }   // reload the items table
  approve;
};
```

- `TargetEntities: ['in/items']`: reload a whole table (here the claim's items).
- `TargetProperties: ['in/status']`: reload single fields.
- `in` is the claim the action is bound to.

Another common case, without actions: when you change an item's **amount**, the claim's **total** (computed on the server) should update on the screen. A side effect on the `amount` field says "when amount changes, reload `total`".

**In our app today we don't need any:** each action changes only the claim it returns. We tested it without side effects. Keep this idea for later, when a step changes more than the one record.

## 9.7 Can we make buttons for other things?

Yes, but there are different kinds of buttons:

| Button | Where it comes from | In our app |
| --- | --- | --- |
| **Delete** | Fiori adds it **by itself** for an entity that can be deleted (CRUD) | yes, next to our buttons |
| **Create** and **Edit** | Fiori adds them by itself when the entity uses **draft** | not shown (no draft in our app; drafts come in the last class) |
| A bound action (Approve) | `UI.DataFieldForAction` | yes, Topics 9 and 10 |
| An **unbound** action or function | `UI.DataFieldForAction` with the name `ClaimService.EntityContainer/…` | possible, see below |

So you don't write a button for **create, update or delete**: those are CRUD, and Fiori makes their buttons from the entity itself. You only describe buttons for **your own** steps (actions), because Fiori can't guess them.

**We tried a function as a button**, to see what happens:

```cds
    { $Type: 'UI.DataFieldForAction', Action: 'ClaimService.EntityContainer/remainingLimit', Label: 'My Limit' },
```

- The **My Limit** button appears above the table, active even with no row ticked (unbound).
- Click it: Fiori opens a popup with the parameters `employee` and `month` (`images/topic-09-function-button.png`).
- Fill in `E002` and `2026-12`, click **My Limit**: the server **is** called (`GET /remainingLimit(employee='E002',month='2026-12')` in the terminal), but **Fiori shows no answer**. The popup just closes.

> **Lesson:** a button is for **doing** something (an action). A **question** (function) is better shown as data on the screen, for example a "Remaining this month" field on the object page. We don't add the My Limit button to our app.

---

**Common mistakes**
- **`Action: 'approve'` without `ClaimService.`:** we tested it: the button shows, but it's active even with **no row ticked**. Fiori no longer treats it as a bound action. In annotations, always write the full name.
- **A typo in the action name** (`'ClaimService.aprove'`): the button is missing, again without an error. Compare with `$metadata`.
- **Buttons stay grey:** tick a row first. Bound actions need a record.
- **Adding a second `UI.LineItem` block** in another file instead of extending the existing one: one replaces the other, and columns or buttons disappear.
- **The Fiori preview still shows the old screen:** reload the browser page (F5). Saving the file restarts the server, but not the browser.
- **"The status shows A, S, N, R, not words."** That's right for now. Showing words and colours is a nice extra (value help / criticality) and not part of today.

---

[← Topic 8: A function, remainingLimit()](08-function-remaining-limit.md) · [All topics](README.md) · [Next: Topic 10: Show a button only when it makes sense →](10-buttons-when-they-make-sense.md)
