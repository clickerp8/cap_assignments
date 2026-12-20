# Class 5, Topic 1: The pain, and what annotations can fix

[← Topic 0: Set up the starter project](00-setup.md) · [All topics](README.md) · [Next: Topic 2: Just enough JavaScript →](02-just-enough-javascript.md)


**New terms**
- **Business rule:** a company rule that the data must follow, such as "a meal can't cost more than 2,000".
- **Declarative constraint:** a rule you write as an annotation, and CAP checks it for you on every create and update.
- **Event handler:** JavaScript that CAP runs automatically when something happens to the data, such as a create. (We start writing them in Topic 5.)

---

## 1.1 The story

Priya Sharma comes back from a client trip and submits an expense claim. Before the money is paid, a finance clerk checks it against the company rules:

| Rule | Example of a broken rule |
| --- | --- |
| An amount must be more than zero | a taxi for 0 |
| An expense can't be in the future | a hotel dated in 2030 |
| One item can't go over its category limit | a dinner for 3,500, but the Meals limit is 2,000 |
| A claim needs at least one item before Submit | an empty claim with status Submitted |

Our app has no clerk. Let's see what happens.

## 1.2 Break it

Start the app:

```bash
cds watch
```

Open `test.http`. Send requests **3, 4, 5 and 6** one by one.

**Result:** all four come back `201 Created`. Our app saved four claims that break company rules. That's the pain.

> Check it: send request 1 again. The bad claims are in the list.

## 1.3 Fix it with what we know: `@assert.range`

We know `@assert.range` from Class 2. Create a new file **`srv/constraints.cds`**:

```cds
using { ClaimService } from './claim-service';

annotate ClaimService.ClaimItems with {
  amount @assert.range: [(0), _];
};
```

- `(0)` in brackets means "more than 0, but not 0 itself".
- `_` means "no upper limit".

`cds watch` restarts by itself. Send request 3 again:

```json
{"error":{"message":"Enter a value between >0 and <Infinity.","code":"ASSERT_RANGE", ...}}
```

`400 Bad Request`. One rule fixed.

**Now try the other three with `@assert.range`:**
- The date: `@assert.range: [_, '2026-12-19']` works today, but tomorrow you'd have to change the code. We need "today", and it changes every day.
- The dinner limit: it lives in another table (Categories). `@assert.range` only takes fixed numbers.
- Submit with no items: we have to look at a *different* entity (the items). `@assert.range` can't.

## 1.4 Fix the rest with `@assert: (case …)`

Since CAP 9.5, you can write a rule as a small `case` expression. Each `when` is a check, and `then` gives the error message.

Replace everything in **`srv/constraints.cds`** with:

```cds
using { ClaimService } from './claim-service';

annotate ClaimService.ClaimItems with {

  amount @assert: (case
    when amount <= 0             then 'Amount must be more than zero'
    when amount > category.limit then 'Amount is over the limit for this category'
  end);

  expenseDate @assert: (case
    when expenseDate > $now then 'Expense date cannot be in the future'
  end);

};

annotate ClaimService.Claims with {

  status @assert: (case
    when status = 'S' and not exists items then 'Add at least one item before you submit'
  end);

};
```

What's new here:
- `category.limit` follows the association to the Categories table, like a path in Class 2.
- `$now` is the current date and time on the server.
- `not exists items` is true when the claim has no items.

We removed `@assert.range` because the first `when` does the same job, with our own message.

## 1.5 Prove it

Send requests 2 to 6 again.

| Request | Result |
| --- | --- |
| 2. Good claim | `201 Created` |
| 3. Amount 0 | `400` Amount must be more than zero |
| 4. Date in the future | `400` Expense date cannot be in the future |
| 5. Dinner 3,500 | `400` Amount is over the limit for this category |
| 6. Submitted, no items | `400` Add at least one item before you submit |

**Bonus:** one item with two problems (date 2030 *and* a 3,500 dinner) gives `MULTIPLE_ERRORS` with both messages. CAP collects them for you.

## 1.6 So why do we need code?

Annotations **check** data: they say yes or no. But a real expense app must also **do** things:

| Need | Why an annotation can't do it |
| --- | --- |
| Give each new claim a number, CLM-2026-007 | You must read the last number and build the next one |
| Lock a claim after it's Submitted | You need the *old* status from the database |
| Fill `submittedAt` and `total` | You must write new values, not just check them |
| Tell the manager about a new claim | You must call something outside the data |

**Rule of thumb: check with annotations, act with code.** For acting, we write JavaScript. Next, Topic 2: just enough JavaScript.

---

**Common mistakes**
- **Nothing happens after adding `@assert: (case …)`.** Check your version with `cds v`: you need `@sap/cds` 9.5 or newer.
- **Putting the rule on `expenses.ClaimItems` (the db entity)** instead of `ClaimService.ClaimItems`. The CAP docs say: put input checks on the service entity.
- **Forgetting `end);`** at the end of the `case`. The compiler error points to the next line, which is confusing.
- **Checking only in the Fiori screen.** Anyone can call the API directly (as we just did with `test.http`), so the service must check.
- **An item with no category passes the limit check.** `category.limit` is empty, so the comparison is not true. If you want to block that, add `@mandatory` to `category`.

---

[← Topic 0: Set up the starter project](00-setup.md) · [All topics](README.md) · [Next: Topic 2: Just enough JavaScript →](02-just-enough-javascript.md)
