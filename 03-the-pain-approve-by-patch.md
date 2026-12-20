# Class 6, Topic 3: The pain, approving a claim with PATCH

[← Topic 2: Code that fills in values, submit date and total](02-submit-date-and-total.md) · [All topics](README.md) · [Next: Topic 4: CRUD, actions and functions →](04-crud-actions-functions.md)

**New terms**
- **Status flow:** the steps a record is allowed to go through, in order. For a claim: New → Submitted → Approved or Rejected.
- **Business step:** something a person *does* in the process, such as "approve". It is more than changing one field: it has rules, a who and a when.

---

## 3.1 The story

Priya submitted her claim. Her manager Arjun must now **approve** it (finance pays) or **reject** it (with a reason, so Priya can fix it).

```
  New ──submit──► Submitted ──approve──► Approved
                       │
                       └────reject────► Rejected
```

Our app has no "approve" button and no "approve" URL. The only thing it can do with a claim is create, read, update or delete it. So today, approving means: **PATCH the status to `A`**. Let's try it.

## 3.2 Break it

Save any file so `cds watch` restarts with fresh data. Add these requests at the end of `test.http`:

```http
### 15. Arjun approves Rahul's SUBMITTED claim CLM-2026-002
PATCH {{svc}}/Claims(c1000000-0000-4000-8000-000000000002)
Content-Type: application/json

{ "status": "A" }

### 16. Approve claim CLM-2026-006, which was NEVER submitted
PATCH {{svc}}/Claims(c1000000-0000-4000-8000-000000000006)
Content-Type: application/json

{ "status": "A" }

### 17. Set a status that doesn't exist
PATCH {{svc}}/Claims(c1000000-0000-4000-8000-000000000003)
Content-Type: application/json

{ "status": "X" }
```

Send them one by one:

| Request | Result | What's wrong |
| --- | --- | --- |
| 15. Approve a submitted claim | `400` "is submitted and cannot be changed" | Our own lock blocks the manager. **The one correct approval is impossible.** |
| 16. Approve a New claim | `200`, `"status": "A"`, `"submittedAt": null` | A claim jumps from New to Approved. Nobody submitted it. Finance would pay it. |
| 17. Status `X` | `200`, `"status": "X"` | An `enum` lists the allowed values, but CAP doesn't check it on save unless we add `@assert.range`. |

## 3.3 Why can't CRUD do it?

CRUD knows only four verbs, and they are about **data**, not about **business**:

| CRUD verb | What it means | What it does NOT know |
| --- | --- | --- |
| Create | "add a row" | why |
| Read | "show rows" | |
| Update (PATCH) | "change some fields of a row" | **which business step** this is |
| Delete | "remove a row" | |

When Arjun sends `PATCH { "status": "A" }`, CAP sees only this:

```
  Claim 002:  status  S ──► A        (one field changed)
```

It does **not** see "Arjun approves Rahul's claim". So CRUD can't answer the questions a real approval must answer:

1. **Is this step allowed now?** An approval is only allowed from Submitted. A PATCH just sets a value. It doesn't know where the claim *came from* or which steps are allowed next.
2. **Is it a title edit or an approval?** Both are the same PATCH. Our lock (`before UPDATE`) can't tell them apart, so it blocks both (request 15) or allows both.
3. **Where does extra input go?** A rejection needs a **reason**. A PATCH can only send fields of the claim, and "reason for this rejection" is input to a *step*, not a field the user should edit freely.
4. **What else must happen?** Approve might set a date, tell the employee, start the payment. A PATCH has nowhere to hang that logic except "some field changed".

**Everyday example:** in your bank app you never "edit the balance field" of your account. You press **Transfer**: a named step with its own rules (enough money? daily limit?) and its own inputs (to whom, how much). The balance changes **as a result** of the step. Our claim status is the same: it should change only as a result of **submit**, **approve** or **reject**.

## 3.4 Why PATCH is the wrong tool, on one slide

Put this on one slide:

| With PATCH on status... | A real "approve" should... |
| --- | --- |
| any status can follow any status | only work on a **Submitted** claim |
| the lock can't tell "Rahul edits" from "Arjun approves" | be its own step, with its own rules |
| reject has nowhere to put a reason | take a **reason** as input |
| nothing says who approved, or when | record who and when (later: only the manager may do it, Class 7) |
| the Fiori user must type `A` into a field | be a **button**: Approve, Reject |

> **Rule:** a status is not a field the user edits. It changes only through **business steps**.

## 3.5 What we want

Instead of "PATCH the status", we want URLs that say the business step:

```http
POST {{svc}}/Claims(…002)/approve
POST {{svc}}/Claims(…002)/reject     { "reason": "Hotel bill missing" }
```

CAP calls these **actions**. That's Topic 4.

---

**Common mistakes**
- **Request 15 gives `200`.** Your lock handler is missing or after `return super.init()`. Check Topic 0, step 0.4.
- **Request 16 gives `400` "is submitted".** Claim 006 is no longer New: you sent request 9 earlier. Save a file to reset the data.
- **"Just add `@assert.range` and we're done."** It stops `X` (request 17), but not 15 or 16: those are valid values in the wrong order. Order needs a step.
- **"Allow the update in the lock when the status is A."** Then Rahul can approve his own claim with one PATCH. That's the trap we avoid with actions.

---

[← Topic 2: Code that fills in values, submit date and total](02-submit-date-and-total.md) · [All topics](README.md) · [Next: Topic 4: CRUD, actions and functions →](04-crud-actions-functions.md)
