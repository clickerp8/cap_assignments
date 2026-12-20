# Class 6, Topic 10: Show a button only when it makes sense

[← Topic 9: Buttons in Fiori, Submit, Approve, Reject](09-fiori-buttons.md) · [All topics](README.md) · [Next: Topic 11: One hole left, who is clicking? (teaser for Class 7) →](11-who-is-clicking.md)

**New terms**
- **`@Core.OperationAvailable`:** an annotation that tells Fiori when an action can be used. When it's false, the button is grey.
- **`$self`:** in an annotation on a bound action, "the record this action belongs to". `$self.status` is the claim's status.
- **Expression in an annotation:** a small condition in brackets, like `( $self.status = 'S' )`. CAP turns it into OData for Fiori.

---

## 10.1 The pain

Open the Fiori preview and open **CLM-2026-005** (New). All three buttons are active. Click **Approve**: error popup, "not submitted, so it cannot be approved".

Our server protects the data, so nothing breaks. But the user clicked a button that could never work. A good app only offers what makes sense **now**:

| Status | Submit | Approve | Reject |
| --- | --- | --- | --- |
| New (`N`) | ✔ | | |
| Submitted (`S`) | | ✔ | ✔ |
| Approved (`A`) | | | |
| Rejected (`R`) | ✔ | | |

This is the status flow from Topic 7, as a table.

## 10.2 The annotation: `srv/annotations.cds`

At the end of the file, replace the `annotate ClaimService.Claims with actions { … }` block from Topic 9 with this:

```cds
// the label and input box of the Reject popup,
// and when each button can be clicked
annotate ClaimService.Claims with actions {
  @Core.OperationAvailable: ( $self.status = 'N' or $self.status = 'R' )
  submit;
  @Core.OperationAvailable: ( $self.status = 'S' )
  approve;
  @Core.OperationAvailable: ( $self.status = 'S' )
  reject (
    reason @title: 'Reason' @UI.MultiLineText
  );
};
```

Read one line as a sentence: "**approve** is available when **this claim's status** is **S**".

- The annotation goes **above** the action name.
- `( … )`: brackets mean "this is an expression, work it out for each claim".
- `$self.status`: the status of the claim the button is for.
- `or`: either condition is enough. It's the CDS way of writing `||`.

It's the same rule as the `if (claim.status !== 'S')` in our handlers, written a second time for the screen.

**Look at `$metadata`** (search for `OperationAvailable`): CAP turned our condition into OData:

```xml
<Annotation Term="Core.OperationAvailable">
  <Eq>
    <Path>in/status</Path>
    <String>S</String>
  </Eq>
</Annotation>
```

`in` is the OData name for "the claim this action is bound to". In CDS we write `$self`.

## 10.3 Prove it

Save any file (fresh data). Reload the Fiori preview (F5).

**On the list page** (tick one row at a time):

| Ticked row | Submit | Approve | Reject |
| --- | --- | --- | --- |
| none | grey | grey | grey |
| CLM-2026-002 (S) | grey | **active** | **active** |
| CLM-2026-005 (N) | **active** | grey | grey |

**On the object page of CLM-2026-006**, click through the whole flow:

| Step | Submit | Approve | Reject |
| --- | --- | --- | --- |
| Open it (New) | **active** | grey | grey |
| Click Submit (now S) | grey | **active** | **active** |
| Click Approve (now A) | grey | grey | grey |

The buttons change by themselves after each click: the action returns the claim, Fiori reads the new status and works out the condition again. Screenshots: `images/topic-10-object-new.png`, `images/topic-10-object-submitted.png`.

> **Several rows ticked?** If at least one ticked row allows the action, the button is active (we tested New + New + Submitted: all three buttons active). Our server checks each claim again, so the wrong ones still get our error.

## 10.4 Both, not either

| | Annotation (`@Core.OperationAvailable`) | Handler (`req.reject(409, …)`) |
| --- | --- | --- |
| Protects | the **user's time**: no useless clicks | the **data** |
| Works for | Fiori only | everyone: Fiori, `test.http`, other systems |
| If it's missing | the user sees an error popup | **wrong data gets saved** |

> **Rule:** never remove the check in the handler because the button is grey. Anyone can call the API directly, as we do in `test.http`. Send request 19 (approve a New claim): still `409`.

---

**Common mistakes**
- **`in.status` instead of `$self.status`:** compile error "'in' is a reserved word". `in` is the name in the OData output, `$self` is the name in CDS.
- **Forgetting the brackets** (`@Core.OperationAvailable: $self.status = 'S'`): compile error "Mismatched '='". A condition needs `( … )`.
- **`'s'` instead of `'S'`:** the button is always grey. Text compares exactly, upper and lower case.
- **`and` instead of `or` for submit:** a claim can't be New **and** Rejected at the same time, so Submit is always grey.
- **Buttons don't change:** reload the browser (F5) after saving.

---

[← Topic 9: Buttons in Fiori, Submit, Approve, Reject](09-fiori-buttons.md) · [All topics](README.md) · [Next: Topic 11: One hole left, who is clicking? (teaser for Class 7) →](11-who-is-clicking.md)
