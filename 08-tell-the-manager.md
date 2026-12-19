# Class 5, Topic 8: Acting after the save, tell the manager

[← Topic 7: Asking the database, `async`/`await` and `SELECT`](07-async-await-select.md) · [All topics](README.md) · [Next: Topic 9: Code that fills in values, submit date and total →](09-submit-date-and-total.md)


**New terms**
- **Side effect:** something our code does *outside* the data, such as sending an email.
- **Notification:** a message that tells someone something happened, such as "a new claim is waiting for you".

---

## 8.1 The need

When Priya submits a claim, her manager Arjun should hear about it. No annotation can send a message. This is the fourth "act" from Topic 1: **call something outside the data.**

Today we print the email in the terminal. In a real project the same spot would send an email, a Microsoft Teams message, or start an SAP Build Process Automation workflow.

## 8.2 Why `after`, not `before`?

| | `before` UPDATE | `after` UPDATE |
| --- | --- | --- |
| Is the claim saved yet? | No. The save could still fail (for example, the Topic 6 lock). | Yes, the save worked. |
| If we email here... | the manager may get an email for a claim that was **never submitted** | the email is always true |

**Rule:** check in `before`, tell the world in `after`.

## 8.3 The handler

Add this below the other handlers, above `return super.init()`:

```js
    // Topic 8: tell the manager after a claim is submitted
    this.after('UPDATE', 'Claims', async (result, req) => {
      if (req.data.status !== 'S') return
      const claim = await SELECT.one.from(Claims)
        .columns('claimNo', 'total', 'employee.name as employee', 'employee.manager.name as manager', 'employee.manager.email as email')
        .where({ ID: req.data.ID })
      if (!claim.manager) {
        console.log(`No manager for ${claim.employee}, so no email`)
        return
      }
      console.log(`
  ------------------------------------------------
  EMAIL to:  ${claim.manager} <${claim.email}>
  Subject:   New expense claim ${claim.claimNo}
  ${claim.employee} submitted claim ${claim.claimNo}
  for ${claim.total} INR. Please review it.
  ------------------------------------------------`)
    })
```

Read it piece by piece:
- `async (result, req)`: in `after`, the result comes first (Topic 5). Here we only need `req`.
- `if (req.data.status !== 'S') return`: only when the user **set the status to Submitted**. A title change sends nothing. `!==` means "is not equal" (the opposite of `===`).
- The `SELECT` uses **paths**: `employee.name` (the claim's employee), `employee.manager.name` (that employee's manager). Two steps along associations, like Class 2.
- `as manager` gives the field a short name in the result.
- `if (!claim.manager)`: `!` means "not". Arjun has no manager in our data, so we skip the email instead of writing to "undefined".
- The template string with backticks can span **several lines** (Topic 2).

## 8.4 Prove it

Use **request 9** from Topic 6, but with claim **005** (Priya's Chennai claim, status New):

```http
### 12. Priya submits CLM-2026-005
PATCH {{svc}}/Claims(c1000000-0000-4000-8000-000000000005)
Content-Type: application/json

{ "status": "S" }
```

The terminal shows:

```
  ------------------------------------------------
  EMAIL to:  Arjun Mehta <arjun.mehta@example.com>
  Subject:   New expense claim CLM-2026-005
  Priya Sharma submitted claim CLM-2026-005
  for 27050.00 INR. Please review it.
  ------------------------------------------------
```

Now three checks:

| Try | Result | Why |
| --- | --- | --- |
| Send request 12 **again** | `400` "is submitted and cannot be changed", **no email** | The Topic 6 lock stopped it in `before`, so `after` never ran |
| Change the title of claim 006 (request 8 with ID 006, if 006 is still New) | Saved, **no email** | Status was not set to S |
| Submit Arjun's claim 003 | Saved, terminal says "No manager for Arjun Mehta, so no email" | Our `if (!claim.manager)` guard |

> The first row is the key lesson: because the email sits in `after`, a failed save never sends a wrong email.

---

**Common mistakes**
- **Putting the email in `before`:** the manager gets an email even when the save fails.
- **Forgetting `return` after the status check:** every update sends an email.
- **`employee.manager.name` with a typo:** the field is just missing (`undefined`), there's no error. Check the spelling against `schema.cds`.
- **`(req, result)` instead of `(result, req)`:** `req.data` is then undefined and the handler crashes.
- **Expecting a real email:** we only print it. Sending real mail needs an email service, which we don't set up in this course.

---

[← Topic 7: Asking the database, `async`/`await` and `SELECT`](07-async-await-select.md) · [All topics](README.md) · [Next: Topic 9: Code that fills in values, submit date and total →](09-submit-date-and-total.md)
