# Class 6, Topic 1: Recap, the handlers we built in Class 5

[← Topic 0: The starter project (end of Class 5, Topic 8)](00-starter-project.md) · [All topics](README.md) · [Next: Topic 2: Code that fills in values, submit date and total →](02-submit-date-and-total.md)

**Terms we already know (one line each, as a reminder)**
- **Event handler:** a function that CAP runs automatically when something happens to the data, such as a create.
- **`before`:** runs before CAP saves, so we can check or change the data.
- **`after`:** runs after CAP saved, so we can tell others or change what the user sees.
- **`on`:** replaces what CAP would normally do. (We saw it once in Class 5. We use it a lot today.)
- **`req`:** the request: what the user asked for, and the data they sent (`req.data`).

---

## 1.1 One slide: what our code does today

Open `srv/claim-service.js` and scroll through it once while showing this table:

| # | Handler | When | What it does | Tool we used |
| --- | --- | --- | --- | --- |
| 1 | Claim number | `before CREATE` | fills `CLM-2026-007` from the last number in the database | `await SELECT.one` |
| 2 | Lock after Submit | `before UPDATE` | refuses any change to a submitted claim | `req.reject` (stops at once) |
| 3 | No duplicate in one claim | `before CREATE` | the same date and category twice | `req.error` (collects errors) |
| 4 | No duplicate across claims | `before CREATE` | the same expense in an older claim | `await SELECT` + `req.error` |
| 5 | Tell the manager | `after UPDATE` | prints the email to the manager | path `employee.manager.name` |

And the annotations in `srv/constraints.cds` check the simple rules (amount > 0, no future date, category limit, no Submit without items).

**The rule in one line:**

> **Check with annotations. Check with code in `before`. Tell the world in `after`.**

## 1.2 Prove it still runs

`cds watch` must be running. In `test.http`, send:

1. **Request 2** (good claim): `201`, `"claimNo": "CLM-2026-007"`. Handler 1 worked.
2. **Request 8** (change submitted CLM-2026-002): `400` "is submitted and cannot be changed". Handler 2 worked.
3. **Request 12** (Priya submits 005): `200`, and the `cds watch` terminal shows the EMAIL to Arjun Mehta. Handler 5 worked.

## 1.3 Quick check: before or after? (2 minutes)

Read each case out loud. Students type **before** or **after** in the chat.

| Case | Answer | Why |
| --- | --- | --- |
| Refuse a taxi over 3,000 | before | We check *before* the save, so the bad data is never saved |
| Send an SMS when a claim is approved | after | Only tell people once the save really worked |
| Fill today's date in `submittedAt` | before | We change the data, so it must happen *before* it's saved |
| Add "(big)" to the title in the list, but not in the database | after | We change only what the user *sees* (Class 5 Topic 5) |

> Case 3 is exactly Topic 2, next. Case 2 is where today's actions start: "approve" is not a normal update, it's a business step.

## 1.4 Bridge to today

Ask the class: *"How does Arjun approve Priya's claim today?"*

Answer: he sends `PATCH` with `{ "status": "A" }`, the same way you change a title. Keep that in mind: it's the pain of Topic 3. But first, Topic 2 fixes two empty fields: `total` and `submittedAt`.

---

**Common mistakes**
- **The app doesn't start after Class 5.** Most often an old handler from Class 5 Topic 5 or a missing bracket. Replace the file with Topic 0, step 0.4. Don't debug it in class.
- **Request 12 gives `400` the second time.** That's handler 2 doing its job: 005 is already submitted. Save any file so `cds watch` restarts with fresh data.
- **"I don't see the email."** It's in the `cds watch` terminal, not in the `test.http` response.
- **Mixing up `req.reject` and `req.error`:** `reject` stops at once with one message. `error` collects messages and CAP sends them all together at the end of `before` (`MULTIPLE_ERRORS`).

---

[← Topic 0: The starter project (end of Class 5, Topic 8)](00-starter-project.md) · [All topics](README.md) · [Next: Topic 2: Code that fills in values, submit date and total →](02-submit-date-and-total.md)
