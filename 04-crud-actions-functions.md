# Class 6, Topic 4: CRUD, actions and functions

[← Topic 3: The pain, approving a claim with PATCH](03-the-pain-approve-by-patch.md) · [All topics](README.md) · [Next: Topic 5: Our first action, approve() →](05-first-action-approve.md)

**New terms**
- **CRUD:** the four standard operations on data: Create, Read, Update, Delete. CAP gives them to every entity for free.
- **Action:** a named business step that **changes** data, such as `approve`. Called with **POST**.
- **Function:** a named question that only **reads** data, such as "how much can I still claim?". Called with **GET**. It must not change anything.
- **Bound:** the action or function belongs to **one record**, such as one claim. The record's key is in the URL.
- **Unbound:** it belongs to the **service as a whole**, not to one record.
- **Parameter:** an input value the caller sends to an action or function, such as a `reason`.

---

## 4.1 Three ways to talk to a service

| | CRUD | Action | Function |
| --- | --- | --- | --- |
| What it is | create, read, update, delete a record | a business step | a business question |
| Changes data? | Create, Update, Delete: yes | **yes** | **no** |
| HTTP method | GET, POST, PATCH, DELETE | **POST** | **GET** |
| Who writes the logic? | CAP, for free | **you**, always | **you**, always |
| Our example | PATCH a claim's title | `approve`, `reject`, `submit` | `remainingLimit` |

> CAP can't guess what "approve" means for your company. So an action or function **always** needs a handler. Declaring it in CDS is not enough.

## 4.2 Bound or unbound?

Ask: **"Is this about one record?"**

| Question | Answer | So it is... |
| --- | --- | --- |
| Approve **this** claim | one claim | **bound** action on Claims |
| Reject **this** claim, with a reason | one claim | **bound** action, with a parameter |
| How much can **this employee** still claim this month? | an employee and a month, not one claim | **unbound** function |
| Close all claims older than a year | many claims | unbound action |

**Bound** is like a button on a record. **Unbound** is like a button on the whole app.

### More examples, from SAP-like apps

| Example | Changes data? | About one record? | So it is | Call |
| --- | --- | --- | --- | --- |
| Release **this** sales order | yes | yes, one order | bound action | `POST /SalesOrders(4711)/release` |
| Cancel **this** order, with a reason | yes | yes | bound action + parameter | `POST /SalesOrders(4711)/cancel` `{ "reason": "…" }` |
| Copy **this** claim as a new one | yes (creates) | yes | bound action | `POST /Claims(…)/copy` |
| Is **this** claim over the category limits? | no | yes | bound function | `GET /Claims(…)/checkLimits()` |
| Price of **this** product for 10 pieces | no | yes, one product | bound function | `GET /Products(42)/price(quantity=10)` |
| Convert 100 USD to INR | no | no record at all | unbound function | `GET /convert(amount=100,from='USD',to='INR')` |
| How much can employee E002 still claim? | no | no (an employee + a month) | unbound function | `GET /remainingLimit(employee='E002')` |
| Import 500 orders from a file | yes | no, many new ones | unbound action | `POST /importOrders` `{ … }` |
| Close all claims older than one year | yes | no, many | unbound action | `POST /closeOldClaims` |

### How to identify them: two questions

```
              Does it CHANGE data?
               /               \
             yes                no
             /                    \
        ACTION (POST)        FUNCTION (GET)
             \                    /
       Is it about ONE record that already exists?
               /               \
             yes                no
             /                    \
         BOUND                  UNBOUND
   (key in the URL:        (straight on the service:
    /Claims(…)/approve)      /remainingLimit(…))
```

**And how to spot each kind in code you didn't write:**

| Where you look | Bound | Unbound |
| --- | --- | --- |
| CDS | inside `entity X … actions { … }` | directly in `service { … }` |
| URL | `/Entity(key)/name` | `/name` |
| `$metadata` | `IsBound="true"` | no `IsBound`, plus an `ActionImport` / `FunctionImport` |
| JavaScript handler | `this.on('name', 'Entity', …)` | `this.on('name', …)` |
| Where the key is in code | `req.params[0]` | (no key) |

> **Tip:** the word in the sentence gives it away. "Approve **this** claim", "price of **this** product": *this* means bound. "Convert **an** amount", "import **files**": no single record, so unbound.

## 4.3 How they look

In CDS (the service file), we'll write this in the next topics:

```cds
service ClaimService {
  entity Claims as projection on db.Claims actions {
    action approve();                  // bound action
    action reject(reason : String);    // bound action with a parameter
  };
  function remainingLimit(employee : String) returns Decimal;  // unbound function
}
```

Bound ones go in an `actions { … }` block after the entity. Unbound ones sit directly in the service.

And how you call them over HTTP:

| Kind | Example call |
| --- | --- |
| Bound action | `POST /odata/v4/claim/Claims(…002)/approve` |
| Bound action with a parameter | `POST …/Claims(…002)/reject` with body `{ "reason": "Bill missing" }` |
| Unbound function | `GET /odata/v4/claim/remainingLimit(employee='E002')` |

> **Note for SAP pros:** strict OData wants the service name in front of a bound action: `Claims(…)/ClaimService.approve`. CAP also accepts the short form `Claims(…)/approve`. We'll use the short form, and show the long one once.

## 4.4 Quick check (3 minutes)

Students answer in the chat: **action or function?** And **bound or unbound?**

| Case | Answer |
| --- | --- |
| Submit this claim | bound action |
| Show the total of all my claims this year | unbound function |
| Copy this claim as a new draft | bound action (it creates data) |
| Is this claim over the category limits? | bound function (it only reads) |

## 4.5 Where you've seen this in SAP

- In an S/4HANA Fiori app, the **Release**, **Approve** or **Post** buttons are usually actions behind the scenes.
- In RAP (the ABAP world), the same idea is also called an **action**. CAP and RAP share the OData words.

---

**Common mistakes**
- **"A function is just a smaller action."** No: a function must **not change** data. If it changes anything, make it an action.
- **Calling an action with GET** (or a function with POST): `405 Method Not Allowed`. Actions use POST, functions use GET.
- **Forgetting `()` on a function call.** The CAP docs say the brackets are always needed in strict OData. CAP lets you leave them out when there are no parameters, but writing them is safer.
- **Expecting CAP to know what "approve" means.** A declared action with no handler gives `501` "Service "ClaimService" has no handler for "approve ClaimService.Claims"". You write the logic, in Topic 5.

---

[← Topic 3: The pain, approving a claim with PATCH](03-the-pain-approve-by-patch.md) · [All topics](README.md) · [Next: Topic 5: Our first action, approve() →](05-first-action-approve.md)
