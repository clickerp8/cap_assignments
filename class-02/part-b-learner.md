# Class 2, Part B: Better models, one problem at a time (learner version)

You start with the project from Part A: Customers, Orders and OrderItems, with sample data and `test.http`.

Every concept follows the same four beats:

| Beat | What happens |
| --- | --- |
| 1. The pain | You run a request and see something go wrong |
| 2. The concept | One new word, explained in one sentence |
| 3. The fix | You change the code. The complete file is shown |
| 4. The proof | You run the same request again, and it's fixed |

| # | Pain | Concept that fixes it |
| --- | --- | --- |
| 2 | An order with no number is saved. Currency and status are empty | `@mandatory` and `default` |
| 3 | `Decimal(10, 2)` is typed again and again | Custom type |
| 4 | A typo like `Shiped` is saved as a status | Enum and `@assert.range` |
| 5 | The same address fields are copied into every entity | Your own aspect |
| 6 | Deleting an order leaves its items behind, and items sent with a new order are lost | Composition |
| 7 | `netAmount` is empty, or plain wrong | Calculated field |
| 8 | One shipment per order, notes, customers with many sales reps | Kinds of associations and compositions |
| 9 | Orders for customers that don't exist, negative quantities, broken emails | `@assert.target`, `@assert.range`, `@assert.format` |
| 10 | Long, meaningless IDs and duplicates in a list of codes | Your own key |
| 11 | A currency that isn't in the list is saved. Finding orders by name takes two requests | Association to a key that isn't ID, paths, nested `$expand` |

Concept 1 (order items) is already in your project from Part A, so we start at Concept 2. Concepts 2 to 5 are in Class 2a. Concepts 6 to 11 are in Class 2b.

**Remember:** `cds watch` keeps the data in memory. Every time you save a file, CAP restarts and reloads the CSV data. Every proof starts fresh. Add each new request at the end of `test.http`.

---

## Concept 2: `@mandatory` and `default`

### The pain

Add this request at the end of `test.http`, and send it:

```http
### 2. Create an order with no number
POST {{service}}/Orders
Content-Type: application/json

{
  "orderDate": "2026-11-03",
  "amount": 500.00,
  "customer_ID": "c0000000-0000-4000-8000-000000000002"
}
```

**What you see:** 201 Created. The order is saved with `"orderNo": null`, `"currency": null` and `"status": null`.

An order with no number. Nobody can find it, nobody can talk about it. And every user must remember to send the currency and the status, every time.

### The concept

- `@mandatory` means the field can't be empty. CAP refuses the request.
- `default` is the value CAP uses when nobody sends one.

### The fix

Replace everything in `db/schema.cds` with:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';

// A company that buys from us
entity Customers : cuid, managed {
  name    : String(100) @mandatory;
  email   : String(100);
  city    : String(50);
  country : String(50);
  orders  : Association to many Orders on orders.customer = $self;
}

// The order header: who, when, how much
entity Orders : cuid, managed {
  orderNo   : String(20) @mandatory;
  orderDate : Date;
  amount    : Decimal(10, 2);
  currency  : String(3) default 'EUR';
  status    : String(20) default 'New';
  customer  : Association to Customers;
  items     : Association to many OrderItems on items.order = $self;
}

// One line of an order: one product, how many, at what price
entity OrderItems : cuid {
  position  : Integer;
  product   : String(100) @mandatory;
  quantity  : Integer;
  unitPrice : Decimal(10, 2);
  netAmount : Decimal(10, 2);
  order     : Association to Orders;
}
```

What changed: `@mandatory` on `name`, `orderNo` and `product`, and a `default` on `currency` and `status`.

### The proof

Send request 2 again.

**Expected result:** 400 Bad Request, `"Provide the missing value."` with `"target": "orderNo"`.

Now add `"orderNo": "ORD-2026-011",` as the first line inside the JSON, and send it again. **Expected result:** 201 Created, with `"currency": "EUR"` and `"status": "New"`, filled in by CAP.

### How `default` works, in detail

A default is a **starting value for new records**. CAP uses it only when a new record is created and the field is left out. Try each row below with a request of your own.

| What you send | What CAP saves | Why |
| --- | --- | --- |
| POST without `currency` | `"EUR"` | The field was left out, so the default fills it |
| POST with `"currency": "USD"` | `"USD"` | A value you send always wins |
| POST with `"currency": null` | `null` | You said "empty" on purpose. CAP respects that |
| PATCH with `"currency": null` | `null` | Defaults only apply when a record is created, never on a change |
| CSV row with an empty currency cell | `null` | CSV loading doesn't use defaults. Fill every cell |

All tested with cds 10.2.

**Defaults for other types:**

```cds
currency  : String(3) default 'EUR';   // text in single quotes
isActive  : Boolean   default true;    // true or false, no quotes
quantity  : Integer   default 1;       // a number, no quotes
orderDate : Date      default $now;    // $now = today's date when the record is created
```

**`default` or `@mandatory`?** Use `default` when there's a sensible value for most records, like `EUR` or `New`. Use `@mandatory` when only the user can know the value, like an order number. You can use both on one field: the default fills it, and nobody can empty it with a PATCH.

### Behind the scenes

Run `cds compile db --to sql` again and look at `sales_Orders`:

```sql
  currency NVARCHAR(3) DEFAULT 'EUR',
  status NVARCHAR(20) DEFAULT 'New',
```

- `default` becomes a real `DEFAULT` rule in the database.
- `@mandatory` adds **nothing** to the SQL. `orderNo` is still a plain `NVARCHAR(20)`. CAP checks it in its own code before it talks to the database. That's why the error comes back as a friendly 400 with a `target`, instead of a database error.
- Why does an empty CSV cell stay null? CSV loading sends every column, and an empty cell is sent as null on purpose. As we saw, a value sent on purpose always wins over the default.

---

## Concept 3: Custom type

### The pain

Look at `schema.cds`. `Decimal(10, 2)` is already typed three times: `amount` in Orders, `unitPrice` and `netAmount` in OrderItems. Same rule each time: money, two decimals. In P2 Purchase Orders, you need it again. Soon it's typed in ten places.

Then finance says: *"Unit prices need three decimals."* Now you must find every copy, and you will miss one. One field rounds, another doesn't, and the totals stop matching.

For example:

```cds
amount      : Decimal(10, 2);   // Orders
unitPrice   : Decimal(10, 2);   // OrderItems
netAmount   : Decimal(10, 2);   // OrderItems
totalAmount : Decimal(12, 2);   // PurchaseOrders  <- someone typed 12
```

### The concept

A **custom type** is a type you name once and reuse everywhere. Change it in one place, and it changes everywhere.

### The fix

In the `db` folder, create a new file `common.cds`:

```cds
namespace sales;

// Money with two decimals. Change it here, and it changes everywhere.
type Amount : Decimal(10, 2);
```

Then replace everything in `db/schema.cds` with:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';
using { sales.Amount } from './common';

// A company that buys from us
entity Customers : cuid, managed {
  name    : String(100) @mandatory;
  email   : String(100);
  city    : String(50);
  country : String(50);
  orders  : Association to many Orders on orders.customer = $self;
}

// The order header: who, when, how much
entity Orders : cuid, managed {
  orderNo   : String(20) @mandatory;
  orderDate : Date;
  amount    : Amount;
  currency  : String(3) default 'EUR';
  status    : String(20) default 'New';
  customer  : Association to Customers;
  items     : Association to many OrderItems on items.order = $self;
}

// One line of an order: one product, how many, at what price
entity OrderItems : cuid {
  position  : Integer;
  product   : String(100) @mandatory;
  quantity  : Integer;
  unitPrice : Amount;
  netAmount : Amount;
  order     : Association to Orders;
}
```

Two things changed in `schema.cds`:

- `using { sales.Amount } from './common';` brings our type in. `./` means "the same folder".
- `amount`, `unitPrice` and `netAmount` now use `Amount`.

### The proof

Add this request and send it:

```http
### 3. An amount with three decimals
POST {{service}}/Orders
Content-Type: application/json

{
  "orderNo": "ORD-2026-012",
  "amount": 12.345
}
```

**Expected result:** 400 Bad Request, `"Value 12.345 is not a valid Decimal(10,2)"`. Try `"unitPrice": 1.234` on an item too: same error, same rule. The rule lives in one place, `Amount`, and every field that uses it follows it. If finance changes the rule, we change one line.

**Common errors**

| You see | Fix |
| --- | --- |
| `Can't find local module './commons'` | Typo in the path. It's `'./common'`, and the file is `db/common.cds` |
| `Artifact "Amount" has not been found` | The `using` line is missing, or `common.cds` doesn't start with `namespace sales;` |

### Behind the scenes

Run `cds compile db --to sql`. The three money columns are still:

```sql
  amount REAL_DECIMAL(10, 2),
  unitPrice REAL_DECIMAL(10, 2),
  netAmount REAL_DECIMAL(10, 2),
```

The name `Amount` has gone. A custom type exists only in your CDS, to keep your model tidy. In the database it's a plain decimal. `REAL_DECIMAL` is how CAP writes a decimal for SQLite. On SAP HANA it becomes `DECIMAL(10, 2)`.

---

## Concept 4: Enum and `@assert.range`

### The pain

Add this request and send it:

```http
### 4. A status with a typo
POST {{service}}/Orders
Content-Type: application/json

{
  "orderNo": "ORD-2026-013",
  "status": "Shiped"
}
```

**What you see:** 201 Created, with `"status": "Shiped"`. Now open this in the browser:

```text
http://localhost:4004/odata/v4/customer/Orders?$filter=status eq 'Shipped'
```

The new order isn't there. To the system, `Shiped` is a different status. Reports, filters and Fiori screens all miss it. Anyone can type anything.

### The concept

An **enum** is a fixed list of allowed values.

### The fix, part 1

Replace everything in `db/common.cds` with:

```cds
namespace sales;

// Money with two decimals. Change it here, and it changes everywhere.
type Amount : Decimal(10, 2);

// The only statuses an order can have
type OrderStatus : String(20) enum {
  New;
  Confirmed;
  Shipped;
  Cancelled;
}
```

When an enum value has no `= '...'`, CAP stores its name. So the database stores `New`, `Shipped`, exactly like our CSV data.

Then replace everything in `db/schema.cds` with:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';
using { sales.Amount, sales.OrderStatus } from './common';

// A company that buys from us
entity Customers : cuid, managed {
  name    : String(100) @mandatory;
  email   : String(100);
  city    : String(50);
  country : String(50);
  orders  : Association to many Orders on orders.customer = $self;
}

// The order header: who, when, how much
entity Orders : cuid, managed {
  orderNo   : String(20) @mandatory;
  orderDate : Date;
  amount    : Amount;
  currency  : String(3) default 'EUR';
  status    : OrderStatus default 'New';
  customer  : Association to Customers;
  items     : Association to many OrderItems on items.order = $self;
}

// One line of an order: one product, how many, at what price
entity OrderItems : cuid {
  position  : Integer;
  product   : String(100) @mandatory;
  quantity  : Integer;
  unitPrice : Amount;
  netAmount : Amount;
  order     : Association to Orders;
}
```

`status : OrderStatus` now uses the enum, and the `using` line brings it in.

Send request 4 again. **What you see:** still 201 Created, with `"status": "Shiped"`. Surprise!

An enum **describes** the allowed values: in the model, the API metadata and later Fiori dropdowns. But on its own, it doesn't **refuse** other values.

### The fix, part 2

Add `@assert.range` on the line above `status`. Replace everything in `db/schema.cds` with:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';
using { sales.Amount, sales.OrderStatus } from './common';

// A company that buys from us
entity Customers : cuid, managed {
  name    : String(100) @mandatory;
  email   : String(100);
  city    : String(50);
  country : String(50);
  orders  : Association to many Orders on orders.customer = $self;
}

// The order header: who, when, how much
entity Orders : cuid, managed {
  orderNo   : String(20) @mandatory;
  orderDate : Date;
  amount    : Amount;
  currency  : String(3) default 'EUR';
  @assert.range
  status    : OrderStatus default 'New';
  customer  : Association to Customers;
  items     : Association to many OrderItems on items.order = $self;
}

// One line of an order: one product, how many, at what price
entity OrderItems : cuid {
  position  : Integer;
  product   : String(100) @mandatory;
  quantity  : Integer;
  unitPrice : Amount;
  netAmount : Amount;
  order     : Association to Orders;
}
```

`@assert.range` on an enum tells CAP: refuse any value that isn't in the list.

### The proof

Send request 4 again.

**Expected result:** 400 Bad Request, `"Enter one of the allowed values: New, Confirmed, Shipped, Cancelled."`

Change `Shiped` to `Shipped` and send again. **Expected result:** 201 Created.

### Behind the scenes

Run `cds compile db --to sql`:

```sql
  status NVARCHAR(20) DEFAULT 'New',
```

The list `New, Confirmed, Shipped, Cancelled` is **not** in the database. The column accepts any text up to 20 characters. CAP itself checks the list before saving, because of `@assert.range`. In the SQL log, a refused status shows the request line and then the 400 right away, with no `[sql]` lines at all. The database was never asked.

---

## Concept 5: Your own aspect

### The pain

Customers have `city` and `country`. In P2, Suppliers need the same two fields. Later, Warehouses and Employees too. So we copy them into each entity.

Then the business says: *"Add a postal code to every address."* Now you edit four entities, and you'll miss one. For example:

```cds
entity Customers  { city : String(50); country : String(50); ... }
entity Suppliers  { city : String(50); country : String(50); ... }
entity Warehouses { city : String(60); country : String(2);  ... }  // copied wrong
```

### The concept

An **aspect** is a ready-made set of fields you add to an entity with one word. You already use two from SAP: `cuid` and `managed`. Now we make our own.

### The fix

Replace everything in `db/common.cds` with:

```cds
namespace sales;

// Money with two decimals. Change it here, and it changes everywhere.
type Amount : Decimal(10, 2);

// The only statuses an order can have
type OrderStatus : String(20) enum {
  New;
  Confirmed;
  Shipped;
  Cancelled;
}

// Address fields that any entity can reuse
aspect Address {
  city    : String(50);
  country : String(50);
}
```

Then replace everything in `db/schema.cds` with:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';
using { sales.Amount, sales.OrderStatus, sales.Address } from './common';

// A company that buys from us
entity Customers : cuid, managed, Address {
  name   : String(100) @mandatory;
  email  : String(100);
  orders : Association to many Orders on orders.customer = $self;
}

// The order header: who, when, how much
entity Orders : cuid, managed {
  orderNo   : String(20) @mandatory;
  orderDate : Date;
  amount    : Amount;
  currency  : String(3) default 'EUR';
  @assert.range
  status    : OrderStatus default 'New';
  customer  : Association to Customers;
  items     : Association to many OrderItems on items.order = $self;
}

// One line of an order: one product, how many, at what price
entity OrderItems : cuid {
  position  : Integer;
  product   : String(100) @mandatory;
  quantity  : Integer;
  unitPrice : Amount;
  netAmount : Amount;
  order     : Association to Orders;
}
```

`entity Customers : cuid, managed, Address` adds the ID, the four who-and-when fields, and the address, with three words. `city` and `country` are gone from inside Customers.

### The proof

Open `http://localhost:4004/odata/v4/customer/Customers` in the browser.

**Expected result:** all 5 customers still show `city` and `country`. The CSV didn't change, because the field names are the same. To add a postal code to every address in the app, you now change one line in `Address`.

### Behind the scenes

Run `cds compile db --to sql` and look at `sales_Customers`:

```sql
CREATE TABLE sales_Customers (
  ID NVARCHAR(36) NOT NULL,
  createdAt TIMESTAMP_TEXT,
  createdBy NVARCHAR(255),
  modifiedAt TIMESTAMP_TEXT,
  modifiedBy NVARCHAR(255),
  city NVARCHAR(50),
  country NVARCHAR(50),
  name NVARCHAR(100),
  email NVARCHAR(100),
  PRIMARY KEY(ID)
);
```

The aspect is **flattened**: `city` and `country` are copied into the table as normal columns, right after the `managed` columns. In the database, there's no "Address" anywhere. An aspect is a copy-paste that CAP does for you, without mistakes.

---

---

# Class 2b starts here

Start `cds watch` in your project from Class 2a. If you didn't finish Concept 5, copy the complete `schema.cds` and `common.cds` from Concept 5's fix first.

## Concept 6: Composition (cascade delete and deep insert)

Our model reads well. Now let's delete and create.

### The pain, part 1: orphans

Add these requests and send them in order:

```http
### 6a. Delete order ORD-2026-001
DELETE {{service}}/Orders(a0000000-0000-4000-8000-000000000001)

### 6b. Its items are still there
GET {{service}}/OrderItems?$filter=order_ID eq a0000000-0000-4000-8000-000000000001&$expand=order
```

**What you see:** 6a gives 204 No Content, the order is gone. 6b gives 200 OK with **2 items**: the keyboards and the mice, with `"order": null`.

Items of an order that no longer exists. They are called **orphans**. They still count in reports, and nobody can see them in any order.

### The pain, part 2: lost items

Add this request and send it:

```http
### 6c. Create an order with its items in one request
POST {{service}}/Orders
Content-Type: application/json

{
  "ID": "a0000000-0000-4000-8000-000000000099",
  "orderNo": "ORD-2026-099",
  "orderDate": "2026-11-02",
  "amount": 279.00,
  "customer_ID": "c0000000-0000-4000-8000-000000000001",
  "items": [
    { "position": 1, "product": "USB-C Hub", "quantity": 3, "unitPrice": 43.00 },
    { "position": 2, "product": "HDMI Cable 2m", "quantity": 5, "unitPrice": 30.00 }
  ]
}
```

**What you see:** 201 Created. But look at the answer: there are **no items**. CAP saved the order and quietly ignored the items.

So with an association, creating one order with two items takes three requests: create the order, copy its ID, then create each item with that ID. If request three fails, you have half an order.

Why? An association says "these are separate things that point to each other". CAP doesn't create or delete the other side for you. But an item isn't separate. It's a **part** of the order.

### The concept

A **composition** links a whole to its parts. The parts live and die with the whole.

Ask one question: **can the child live without the parent?**

| Parent and child | Can the child live alone? | Use |
| --- | --- | --- |
| Order and its customer | Yes, the customer stays | Association |
| Order and its items | No, an item without an order means nothing | Composition |
| Purchase order and its supplier | Yes | Association |
| Invoice and its lines | No | Composition |

### The fix

One word changes: `Association to many` becomes `Composition of many`. Replace everything in `db/schema.cds` with:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';
using { sales.Amount, sales.OrderStatus, sales.Address } from './common';

// A company that buys from us
entity Customers : cuid, managed, Address {
  name   : String(100) @mandatory;
  email  : String(100);
  orders : Association to many Orders on orders.customer = $self;
}

// The order header: who, when, how much
entity Orders : cuid, managed {
  orderNo   : String(20) @mandatory;
  orderDate : Date;
  amount    : Amount;
  currency  : String(3) default 'EUR';
  @assert.range
  status    : OrderStatus default 'New';
  customer  : Association to Customers;
  // Composition: the items are PART of the order. Delete the order, the items go too.
  items     : Composition of many OrderItems on items.order = $self;
}

// One line of an order: one product, how many, at what price
entity OrderItems : cuid {
  position  : Integer;
  product   : String(100) @mandatory;
  quantity  : Integer;
  unitPrice : Amount;
  netAmount : Amount;
  order     : Association to Orders;
}
```

Saving restarts CAP, so the deleted order is back, with fresh data.

### The proof

Send 6a and 6b again.

**Expected result:** 6a gives 204. 6b gives 200 OK with an **empty list**. The items were deleted with their order. This is called **cascade delete**.

Send 6c again.

**Expected result:** 201 Created, and this time the answer has both items, each with its own new `ID` and `"order_ID": "a0000000-0000-4000-8000-000000000099"`. Creating a parent and its children in one request is called a **deep insert**.

**Common errors**

| You see | Fix |
| --- | --- |
| 6c gives 500 and `UNIQUE constraint failed: sales_Orders.ID` | You sent it twice. Save any file to restart CAP, or delete order 099 first |
| 6b still shows 2 items after the fix | The file wasn't saved, or `Association` is still there |
| `415 Unsupported Media Type` | `Content-Type: application/json` is missing, or there's no empty line before the JSON |

### Behind the scenes

**The SQL tables didn't change.** Run `cds compile db --to sql` and compare: `sales_Orders` and `sales_OrderItems` look the same as before the fix. Association or composition, the columns are identical. So what changed? **What CAP does at runtime.** Look at the SQL log for 6c and 6a.

Deep insert (6c), shortened:

```text
[sql] - BEGIN
[sql] - INSERT INTO sales_Orders (ID,createdAt,createdBy,...,customer_ID) ...
[sql] - INSERT INTO sales_OrderItems (ID,position,product,quantity,unitPrice,netAmount,order_ID) ...
        [ { ID: '0ac8d622-...', product: 'USB-C Hub', ..., order_ID: 'a0000000-...-000000000099' },
          { ID: '5fa21ba7-...', product: 'HDMI Cable 2m', ..., order_ID: 'a0000000-...-000000000099' } ]
[sql] - SELECT ... FROM ...
[sql] - COMMIT
```

CAP wrote **two** INSERTs: one for the order, one for both items. It made an `ID` for each item and filled in `order_ID` for us. And both INSERTs sit in one transaction: if the items fail, the order is rolled back too. No half orders.

Cascade delete (6a), shortened:

```text
[sql] - BEGIN
[sql] - DELETE FROM sales_OrderItems AS "$i" WHERE exists (SELECT 1 ... WHERE "$O".ID = "$i".order_ID ...) [ 'a0000000-...-000000000001' ]
[sql] - DELETE FROM sales_Orders AS "$O" WHERE ... [ 'a0000000-...-000000000001' ]
[sql] - COMMIT
```

CAP deletes the **children first**, then the parent, in one transaction.

CAP also tells the outside world. Run:

```bash
cds compile srv --to edmx
```

This prints the service's **metadata**, the same document as `/odata/v4/customer/$metadata`. Find `items`:

```xml
<NavigationProperty Name="items" Type="Collection(CustomerService.OrderItems)" Partner="order">
  <OnDelete Action="Cascade"/>
</NavigationProperty>
```

`OnDelete Action="Cascade"` tells any app that reads the metadata, like Fiori: "delete an order, and its items go too". Find `customer` too: it has `<ReferentialConstraint Property="customer_ID" .../>`, which says "`customer_ID` is the foreign key for this link".

---

## Concept 7: Calculated field

### The pain

Look at the items from 6c, or open `Orders?$expand=items` in the browser. Every item from the CSV shows `"netAmount": null`. Nobody calculated it.

So let's send it ourselves. Add this request and send it:

```http
### 7. An item with a wrong net amount
POST {{service}}/OrderItems
Content-Type: application/json

{
  "product": "Wireless Keyboard",
  "quantity": 5,
  "unitPrice": 150.00,
  "netAmount": 700.00,
  "order_ID": "a0000000-0000-4000-8000-000000000003"
}
```

**What you see:** 201 Created with `"netAmount": "700.00"`. But 5 × 150 is 750. CAP stored a wrong number, because it trusts whatever we send. A stored total can always disagree with its own parts.

### The concept

A **calculated field** is a field CAP works out from other fields when you read it. Nothing is stored, so it can't be wrong.

### The fix

Change one line in OrderItems: `netAmount : Amount;` becomes `netAmount : Amount = quantity * unitPrice;`. Replace everything in `db/schema.cds` with:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';
using { sales.Amount, sales.OrderStatus, sales.Address } from './common';

// A company that buys from us
entity Customers : cuid, managed, Address {
  name   : String(100) @mandatory;
  email  : String(100);
  orders : Association to many Orders on orders.customer = $self;
}

// The order header: who, when, how much
entity Orders : cuid, managed {
  orderNo   : String(20) @mandatory;
  orderDate : Date;
  amount    : Amount;
  currency  : String(3) default 'EUR';
  @assert.range
  status    : OrderStatus default 'New';
  customer  : Association to Customers;
  // Composition: the items are PART of the order. Delete the order, the items go too.
  items     : Composition of many OrderItems on items.order = $self;
}

// One line of an order: one product, how many, at what price
entity OrderItems : cuid {
  position  : Integer;
  product   : String(100) @mandatory;
  quantity  : Integer;
  unitPrice : Amount;
  netAmount : Amount = quantity * unitPrice;
  order     : Association to Orders;
}
```

### The proof

Send request 7 again.

**Expected result:** 201 Created with `"netAmount": "750.00"`. CAP ignored our 700 and calculated the right value. Open `Orders?$expand=items` in the browser: every CSV item now has a `netAmount`, for example 750.00 for the keyboards and 500.00 for the mice.

**Screenshot 1 for the group:** the answer of request 7, showing `"netAmount": "750.00"`.

This is the model for Part C's final test. Concept 8 adds a few more entities around it.


### Behind the scenes

Run `cds compile db --to sql`. In `sales_OrderItems`, the `netAmount` column is **gone**. Now run:

```bash
cds compile srv --to sql
```

and find the OrderItems view:

```sql
CREATE VIEW CustomerService_OrderItems AS SELECT
  OrderItems_0.ID,
  OrderItems_0.position,
  OrderItems_0.product,
  OrderItems_0.quantity,
  OrderItems_0.unitPrice,
  OrderItems_0.quantity * OrderItems_0.unitPrice AS netAmount,
  OrderItems_0.order_ID
FROM sales_OrderItems AS OrderItems_0;
```

There it is: `quantity * unitPrice AS netAmount`. The database works it out each time someone reads an item. Nothing is stored, so nothing can be stale or wrong.

---

## Concept 8: Kinds of associations and compositions

So far we used three links: an order points to its customer, a customer finds its orders, an order owns its items. Real models need a few more shapes. Here they all are, side by side.

### The pain

The business asks for three more things:

1. **Shipments.** Each order is shipped once, with a carrier and a tracking number.
2. **Notes.** Users want to add short notes to an order, like "Deliver before noon".
3. **Sales reps.** One customer is served by several sales reps. One rep serves several customers.

Try the obvious way for number 3. In `Customers`, someone writes `reps : Association to many SalesReps;` with no `on`. CAP refuses:

```text
Expected association with target cardinality 'to many' to have an ON-condition
```

Why? A customer row can't hold a list of rep IDs in one column. And a rep can't hold one `customer_ID`, because a rep has many customers. We need a different shape.

### The concept: two questions decide every link

**Question 1: Who creates the foreign key?** A **foreign key** is a column that holds another record's key, like `customer_ID`.

- **Managed:** CAP creates the foreign key column for you. You just write `Association to Customers`.
- **Unmanaged:** you write the `on` condition yourself, and CAP creates no column. It finds the matching records with your condition.

**Question 2: How many on the other side?** **To one** (`Association to`) or **to many** (`Association to many`).

Then the question from Concept 6: **can the child live alone?** Yes means association, no means composition.

| Kind | Example in our model | What CAP creates | Use it for |
| --- | --- | --- | --- |
| Managed to-one association | `customer : Association to Customers;` | Column `customer_ID` in Orders | Pointing to one separate thing |
| Unmanaged to-many association | `orders : Association to many Orders on orders.customer = $self;` | Nothing. It uses the **backlink** `orders.customer` | The other direction of a to-one |
| Managed to-many association | `reps : Association to many SalesReps;` | **Not allowed.** CAP gives the error above | Use a link entity instead |
| Managed to-one composition | `shipment : Composition of one Shipments;` | Column `shipment_ID` in Orders | One part that belongs to one parent |
| Unmanaged to-many composition | `items : Composition of many OrderItems on items.order = $self;` | Nothing in Orders. `order_ID` lives in OrderItems | Many parts with their own entity |
| Composition of an aspect | `notes : Composition of many { key ID : UUID; text : String(500); };` | A new table `sales_Orders_notes` with a column `up__ID` that points to the parent | Small parts that never need their own name |
| Many-to-many | Customers and SalesReps, through `CustomerReps` | A **link entity**: one row per pair | Each side has many of the other |

`Association to` and `Association to one` mean the same thing.

### The fix

Replace everything in `db/schema.cds` with:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';
using { sales.Amount, sales.OrderStatus, sales.Address } from './common';

// A company that buys from us
entity Customers : cuid, managed, Address {
  name   : String(100) @mandatory;
  email  : String(100);
  orders : Association to many Orders on orders.customer = $self;
  // Many-to-many, part 1: this customer's links to sales reps
  reps   : Association to many CustomerReps on reps.customer = $self;
}

// The order header: who, when, how much
entity Orders : cuid, managed {
  orderNo   : String(20) @mandatory;
  orderDate : Date;
  amount    : Amount;
  currency  : String(3) default 'EUR';
  @assert.range
  status    : OrderStatus default 'New';
  customer  : Association to Customers;
  // Composition: the items are PART of the order. Delete the order, the items go too.
  items     : Composition of many OrderItems on items.order = $self;
  // Composition of one: each order has at most one shipment
  shipment  : Composition of one Shipments;
  // Composition of an aspect: CAP creates the entity Orders.notes for us
  notes     : Composition of many {
                key ID   : UUID;
                text     : String(500);
              };
}

// One line of an order: one product, how many, at what price
entity OrderItems : cuid {
  position  : Integer;
  product   : String(100) @mandatory;
  quantity  : Integer;
  unitPrice : Amount;
  netAmount : Amount = quantity * unitPrice;
  order     : Association to Orders;
}

// The shipment of one order. It only lives inside its order.
entity Shipments : cuid {
  carrier    : String(50);
  trackingNo : String(30);
  shippedOn  : Date;
}

// A person in our sales team
entity SalesReps : cuid {
  name      : String(100) @mandatory;
  customers : Association to many CustomerReps on customers.rep = $self;
}

// Many-to-many, part 2: the link entity. One row = one customer served by one rep.
entity CustomerReps : cuid {
  customer : Association to Customers;
  rep      : Association to SalesReps;
}
```

What's new:

- `shipment : Composition of one Shipments` adds a column `shipment_ID` to Orders. The shipment lives and dies with its order.
- `notes : Composition of many { ... }` has no entity name. CAP creates an entity called `Orders.notes` for us, with `up__ID` pointing to the order.
- `CustomerReps` is the **link entity**. Each row says "this customer is served by this rep". Customers and SalesReps both reach it with an unmanaged to-many association.

Replace everything in `srv/customer-service.cds` with:

```cds
using sales from '../db/schema';

service CustomerService {
  entity Customers    as projection on sales.Customers;
  entity Orders       as projection on sales.Orders;
  entity OrderItems   as projection on sales.OrderItems;
  entity SalesReps    as projection on sales.SalesReps;
  entity CustomerReps as projection on sales.CustomerReps;
}
```

Create `db/data/sales-SalesReps.csv`:

```csv
ID,name
e0000000-0000-4000-8000-000000000001,Priya Sharma
e0000000-0000-4000-8000-000000000002,Rahul Verma
```

Create `db/data/sales-CustomerReps.csv`:

```csv
ID,customer_ID,rep_ID
f0000000-0000-4000-8000-000000000001,c0000000-0000-4000-8000-000000000001,e0000000-0000-4000-8000-000000000001
f0000000-0000-4000-8000-000000000002,c0000000-0000-4000-8000-000000000001,e0000000-0000-4000-8000-000000000002
f0000000-0000-4000-8000-000000000003,c0000000-0000-4000-8000-000000000002,e0000000-0000-4000-8000-000000000001
```

Acme Corp has two reps. Priya serves two customers. That's many-to-many.

### The proof

Add these requests at the end of `test.http`, and send them in order:

```http
### 8a. Many-to-many: Acme Corp and its sales reps
GET {{service}}/Customers(c0000000-0000-4000-8000-000000000001)?$select=name&$expand=reps($expand=rep($select=name))

### 8b. Many-to-many, other side: Priya and her customers
GET {{service}}/SalesReps(e0000000-0000-4000-8000-000000000001)?$expand=customers($expand=customer($select=name))

### 8c. Deep insert: an order with its shipment and two notes
POST {{service}}/Orders
Content-Type: application/json

{
  "ID": "a0000000-0000-4000-8000-000000000098",
  "orderNo": "ORD-2026-098",
  "customer_ID": "c0000000-0000-4000-8000-000000000003",
  "shipment": { "carrier": "DHL", "trackingNo": "DHL-555123", "shippedOn": "2026-11-04" },
  "notes": [
    { "text": "Deliver before noon" },
    { "text": "Call on arrival" }
  ]
}

### 8d. Read it back with its shipment and notes
GET {{service}}/Orders(a0000000-0000-4000-8000-000000000098)?$select=orderNo&$expand=shipment,notes

### 8e. Delete it: the shipment and the notes go too
DELETE {{service}}/Orders(a0000000-0000-4000-8000-000000000098)
```

**Expected results** (tested with cds 10.2)

| Request | Status | What you see |
| --- | --- | --- |
| 8a | 200 OK | Acme Corp with 2 links, one to Priya Sharma and one to Rahul Verma |
| 8b | 200 OK | Priya Sharma with Acme Corp and Global Logistics |
| 8c | 201 Created | The order. The shipment is an object `{ }`, because it's to-one. The notes are a list `[ ]`, because they're to-many |
| 8d | 200 OK | `shipment` with DHL, and `notes` with 2 entries, each with `up__ID` = the order's ID |
| 8e | 204 No Content | The order, its shipment and its notes are all deleted |

Open `http://localhost:4004/odata/v4/customer/$metadata` and look for `EntitySet Name=`. You'll find `Shipments` and `Orders_notes`, which we never listed in the service. CAP exposes composition targets automatically, but only through their parent. `GET /Orders_notes` directly returns 405.

**Screenshot for the group:** the answer of 8d.

**Common errors**

| You see | Fix |
| --- | --- |
| `Expected association with target cardinality 'to many' to have an ON-condition` | A to-many association needs `on ... = $self`, or a link entity for many-to-many |
| 8a shows `reps: []` | Check the file name `sales-CustomerReps.csv` and its `customer_ID` values |
| 8c gives 500 and `UNIQUE constraint failed` | You sent it twice. Send 8e first, or save a file to restart CAP |
| 8c answer has no `notes` | The JSON field must be `notes`, a list in `[ ]` |

### Behind the scenes

Run `cds compile db --to sql` and find these tables (shortened):

```sql
CREATE TABLE sales_Orders (
  ...
  customer_ID NVARCHAR(36),
  shipment_ID NVARCHAR(36),
  PRIMARY KEY(ID)
);

CREATE TABLE sales_Orders_notes (
  up__ID NVARCHAR(36) NOT NULL,
  ID NVARCHAR(36) NOT NULL,
  text NVARCHAR(500),
  PRIMARY KEY(up__ID, ID)
);

CREATE TABLE sales_CustomerReps (
  ID NVARCHAR(36) NOT NULL,
  customer_ID NVARCHAR(36),
  rep_ID NVARCHAR(36),
  PRIMARY KEY(ID)
);
```

| Link | What CAP made |
| --- | --- |
| `shipment : Composition of one Shipments` (managed) | A foreign key `shipment_ID` in **Orders**, the parent |
| `items : Composition of many ... on ...` (unmanaged) | A foreign key `order_ID` in **OrderItems**, the child |
| `notes : Composition of many { ... }` (aspect) | A whole new table `sales_Orders_notes`. `up__ID` points "up" to the parent order. Its primary key is two columns together: `up__ID` and `ID` |
| Many-to-many through `CustomerReps` | One table with two foreign keys: `customer_ID` and `rep_ID` |

So managed vs unmanaged is simply: **where does the foreign key column live?** Managed: in the entity that has the association. Unmanaged: on the other side, and your `on` condition points to it.

### Behind the scenes: how CAP finds the reps with no column in Customers or SalesReps

You may wonder: "Customers has no reps column, and SalesReps has no customers column. So how does CAP find them?" Here's how, in two steps.

**Step 1: the columns are in the middle.** In the `cds compile db --to sql` output above, look at the three tables side by side:

| Table | Columns that link | Why |
| --- | --- | --- |
| `sales_Customers` | none | `reps : Association to many CustomerReps on ...` only searches |
| `sales_SalesReps` | none | `customers : Association to many CustomerReps on ...` only searches |
| `sales_CustomerReps` | `customer_ID`, `rep_ID` | `customer : Association to Customers` and `rep : Association to SalesReps`, both managed |

Many-to-many still needs columns. They just live in the link table, not in either side.

**Step 2: watch CAP use them.** The SQL log from Part A must be on (the `"cds"` block in `package.json`). Send this request:

```http
### 8f. Acme's reps: watch the SQL in the terminal
GET {{service}}/Customers(c0000000-0000-4000-8000-000000000001)?$select=name&$expand=reps($select=ID;$expand=rep($select=name))
```

**Expected result** (tested with cds 10.2): Acme Corp with two reps, Priya Sharma and Rahul Verma. The terminal shows one long `SELECT`. Hidden inside it are the two lines that matter:

```sql
... FROM CustomerService_CustomerReps as "$r" WHERE "$C".ID = "$r".customer_ID ...
... FROM CustomerService_SalesReps   as "$r2" WHERE "$r".rep_ID = "$r2".ID ...
```

Read them in plain English. `$C` is the customer, `$r` is a row in CustomerReps, and `$r2` is a sales rep:

1. "In CustomerReps, find the rows whose `customer_ID` is this customer's ID." That's the `on reps.customer = $self` condition, turned into SQL.
2. "For each of those rows, take `rep_ID` and find the sales rep with that ID." That's the managed association `rep`.

So there's no magic. CAP turns each `on` condition into a `WHERE` that searches the link table, and each managed association into a `WHERE` that looks up one ID. It's exactly what we did by hand in Excel sheet 5.


---

## Concept 9: Data checks (`@assert.target`, `@assert.range` on numbers, `@assert.format`)

`@mandatory` stops empty values, and the enum stops wrong statuses. But wrong data can still get in through other doors.

### The pain

Add these requests at the end of `test.http`, and send them:

```http
### 9a. An order for a customer that doesn't exist
POST {{service}}/Orders
Content-Type: application/json

{
  "orderNo": "ORD-2026-200",
  "customer_ID": "c0000000-0000-4000-8000-000000000999"
}

### 9b. An item with a negative quantity
POST {{service}}/OrderItems
Content-Type: application/json

{
  "product": "Wireless Keyboard",
  "quantity": -5,
  "unitPrice": 150.00,
  "order_ID": "a0000000-0000-4000-8000-000000000003"
}

### 9c. A customer with a broken email
POST {{service}}/Customers
Content-Type: application/json

{
  "name": "Test Co",
  "email": "not-an-email"
}
```

**What you see:** all three give 201 Created.

- 9a: an order points to customer `...999`, who doesn't exist. `$expand=customer` returns `null`. The order belongs to nobody.
- 9b: minus 5 keyboards. The calculated `netAmount` is -750.00, and it pulls every sales total down.
- 9c: an email nobody can send to.

### The concept

An **assertion** is a rule CAP checks before it saves. If the data breaks the rule, CAP refuses it with a 400.

| Annotation | Checks that | Example |
| --- | --- | --- |
| `@assert.target` | The record an association points to really exists | No order for customer `...999` |
| `@assert.range: [min, max]` | A number is between min and max (both included) | Quantity from 1 to 9999 |
| `@assert.format: '<pattern>'` | Text matches a pattern | An email has `@` and a dot |

A **pattern**, also called a **regular expression**, is a short code that describes what text should look like. `^[^@ ]+@[^@ ]+[.][^@ ]+$` means: some characters without `@` or spaces, then `@`, then more characters, a dot, and more characters. You don't need to write patterns from memory. Copy them, or ask Claude for one.

### The fix

The model below keeps everything from Concept 8, adds the three checks, and adds the `Currencies` entity we use in Concept 10. Replace everything in `db/schema.cds` with:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';
using { sales.Amount, sales.OrderStatus, sales.Address } from './common';

// A company that buys from us
entity Customers : cuid, managed, Address {
  name   : String(100) @mandatory;
  @assert.format: '^[^@ ]+@[^@ ]+[.][^@ ]+$'
  email  : String(100);
  orders : Association to many Orders on orders.customer = $self;
  // Many-to-many, part 1: this customer's links to sales reps
  reps   : Association to many CustomerReps on reps.customer = $self;
}

// The order header: who, when, how much
entity Orders : cuid, managed {
  orderNo   : String(20) @mandatory;
  orderDate : Date;
  amount    : Amount;
  currency  : String(3) default 'EUR';
  @assert.range
  status    : OrderStatus default 'New';
  @assert.target
  customer  : Association to Customers;
  // Composition: the items are PART of the order. Delete the order, the items go too.
  items     : Composition of many OrderItems on items.order = $self;
  // Composition of one: each order has at most one shipment
  shipment  : Composition of one Shipments;
  // Composition of an aspect: CAP creates the entity Orders.notes for us
  notes     : Composition of many {
                key ID   : UUID;
                text     : String(500);
              };
}

// One line of an order: one product, how many, at what price
entity OrderItems : cuid {
  position  : Integer;
  product   : String(100) @mandatory;
  @assert.range: [1, 9999]
  quantity  : Integer;
  @assert.range: [0, 999999]
  unitPrice : Amount;
  netAmount : Amount = quantity * unitPrice;
  order     : Association to Orders;
}

// The shipment of one order. It only lives inside its order.
entity Shipments : cuid {
  carrier    : String(50);
  trackingNo : String(30);
  shippedOn  : Date;
}

// A person in our sales team
entity SalesReps : cuid {
  name      : String(100) @mandatory;
  customers : Association to many CustomerReps on customers.rep = $self;
}

// Many-to-many, part 2: the link entity. One row = one customer served by one rep.
entity CustomerReps : cuid {
  customer : Association to Customers;
  rep      : Association to SalesReps;
}

// A list of currencies, with a key we choose ourselves
entity Currencies {
  key code : String(3);
  name     : String(50);
}
```

Four annotations are new:

- `@assert.format` above `email` in Customers.
- `@assert.target` above `customer` in Orders.
- `@assert.range: [1, 9999]` above `quantity` and `@assert.range: [0, 999999]` above `unitPrice` in OrderItems.

Replace everything in `srv/customer-service.cds` with:

```cds
using sales from '../db/schema';

service CustomerService {
  entity Customers    as projection on sales.Customers;
  entity Orders       as projection on sales.Orders;
  entity OrderItems   as projection on sales.OrderItems;
  entity SalesReps    as projection on sales.SalesReps;
  entity CustomerReps as projection on sales.CustomerReps;
  entity Currencies   as projection on sales.Currencies;
}
```

Create `db/data/sales-Currencies.csv`:

```csv
code,name
EUR,Euro
USD,US Dollar
INR,Indian Rupee
GBP,British Pound
```

### The proof

Send 9a, 9b and 9c again.

**Expected results** (tested with cds 10.2)

| Request | Status | Message |
| --- | --- | --- |
| 9a | 400 | `"Target with this key doesn't exist."`, target `customer_ID` |
| 9b | 400 | `"Enter a value between 1 and 9999."`, target `quantity` |
| 9c | 400 | `"Enter a value matching the pattern ^[^@ ]+@[^@ ]+[.][^@ ]+$."`, target `email` |

Now fix each request (an existing customer ID, quantity 5, `info@test.example`) and send again. **Expected result:** 201 Created each time.

The checks also run inside a deep insert. Send 6c with `"quantity": -1` in one item: the whole order is refused, with target `items[0]/quantity`. Nothing is saved, not even the header.

**Common errors**

| You see | Fix |
| --- | --- |
| Every email is refused, even correct ones | A typo in the pattern. Copy it exactly, in single quotes |
| `@assert.range` on a number does nothing | You wrote `@assert.range` without `: [min, max]`. Without values, it only works on enums |
| CSV rows with a wrong email still load | Correct. Checks run on requests, not on CSV loading. Keep your CSV clean |

### Behind the scenes

Run `cds compile db --to sql`: the tables didn't change. Like `@mandatory`, assertions are checks in CAP's code, not database rules.

The SQL log shows how `@assert.target` works. For 9a:

```text
[odata] - POST /odata/v4/customer/Orders
[sql] - BEGIN
[sql] - SELECT ... FROM (SELECT 1 as "1" FROM CustomerService_Customers as "$C" WHERE "$C".ID = ? LIMIT ? ) [ 'c0000000-0000-4000-8000-000000000999', 1 ]
[sql] - ROLLBACK
[odata] - 400 - Error: Target with this key doesn't exist.
```

Before saving, CAP asks the database: "is there a customer with this ID?" The answer is no, so CAP cancels with `ROLLBACK` and never runs the `INSERT`. That extra SELECT is the price of the check. It's small, but it's why `@assert.target` is something you switch on where you need it, not everywhere.

---

## Concept 10: Your own key

### The pain

Every entity so far uses `cuid`, so every key is a long ID like `c0000000-0000-4000-8000-000000000001`. That's right for orders and customers. But think of a list of currencies:

- To read the euro, you'd type `Currencies(5f3a9c2e-...)` instead of `Currencies('EUR')`.
- Nothing stops two rows both called `EUR`. Each gets its own new ID, so the database sees no duplicate.

For a list where everyone already knows the code, a made-up ID only gets in the way.

### The concept

A **key** is the field that identifies a record. `cuid` makes a key called `ID` for us. With `key`, we choose the key field ourselves. A key from the business world, like a currency code, is called a **natural key**.

| Use `cuid` when | Use your own `key` when |
| --- | --- |
| Records have no short, stable business code: orders, customers, items | Everyone knows a short code that never changes: currencies, countries, units |
| Users create records in the app | The list is fixed and loaded from a CSV |

### The fix

Already done in Concept 9. Look at the end of `db/schema.cds`:

```cds
entity Currencies {
  key code : String(3);
  name     : String(50);
}
```

No `cuid`. `key code` makes the currency code itself the key.

### The proof

Add these requests and send them:

```http
### 10a. Read one currency by its code
GET {{service}}/Currencies('EUR')

### 10b. Try to create EUR again
POST {{service}}/Currencies
Content-Type: application/json

{
  "code": "EUR",
  "name": "Euro again"
}
```

**Expected results** (tested with cds 10.2)

| Request | Status | What you see |
| --- | --- | --- |
| 10a | 200 OK | `{ "code": "EUR", "name": "Euro" }`. A short, readable address |
| 10b | 500 | `"UNIQUE constraint failed: sales_Currencies.code"`. A key must be unique, so the database refuses a second EUR |

A text key goes in single quotes in the address: `Currencies('EUR')`. A `cuid` key has no quotes: `Orders(a0000000-...)`.

The 500 comes from the local database, SQLite. It means "refused", even though the number looks like a crash.

In Class 4, this list becomes a dropdown in the Fiori screen.

### Behind the scenes

Run `cds compile db --to sql`:

```sql
CREATE TABLE sales_Currencies (
  code NVARCHAR(3) NOT NULL,
  name NVARCHAR(50),
  PRIMARY KEY(code)
);
```

- No `ID` column. `code` is the primary key, and it's `NOT NULL`, so every currency must have a code.
- `PRIMARY KEY(code)` is a real database rule. That's why the duplicate `EUR` was refused by the database itself, with a 500, and not by CAP with a 400.

## Concept 11: More with links (filter, a key that isn't ID, two-level expand)

### The pain

Add these requests at the end of `test.http`, and send them:

```http
### 11a. A currency that doesn't exist is saved
POST {{service}}/Orders
Content-Type: application/json

{
  "orderNo": "ORD-2026-101",
  "currency": "XYZ",
  "customer_ID": "c0000000-0000-4000-8000-000000000001"
}

### 11b. The orders of Acme Corp, when you only know the name
GET {{service}}/Customers?$filter=name eq 'Acme Corp'&$select=ID
```

**What you see** (tested with cds 10.2)

| Request | Status | What you see |
| --- | --- | --- |
| 11a | 201 Created | Saved with `"currency": "XYZ"`. We have a Currencies list since Concept 10, but `currency` is plain text. Nothing connects the two |
| 11b | 200 OK | Acme's long ID. Now you'd copy it into a second request, `Orders?$filter=customer_ID eq ...`. Two requests, and a copy-paste, for one simple question |

Two pains:

1. `currency` should point to a row in Currencies, the same way `customer` points to a row in Customers.
2. We want to ask for orders by the customer's **name**, in one request.

### The concept

- An association can point to an entity whose key is **not** called `ID`. The new column is always named **link name + `_` + the key name of the target**. For Currencies, the key is `code`, so `currency` becomes the column `currency_code`.
- A **path** is a link name, then `/`, then a field. In a filter, `customer/name` means "follow the link `customer`, then read `name`". CAP looks up the customer for us.
- `$expand` can be **nested**. `orders($expand=items)` means "expand the orders, and inside each order, expand its items".

### The fix

**Step 1.** Open `db/schema.cds`. In `Orders`, replace the line `currency  : String(3) default 'EUR';` with these two lines:

```cds
  @assert.target
  currency  : Association to Currencies default 'EUR';
```

The complete file is now:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';
using { sales.Amount, sales.OrderStatus, sales.Address } from './common';

// A company that buys from us
entity Customers : cuid, managed, Address {
  name   : String(100) @mandatory;
  @assert.format: '^[^@ ]+@[^@ ]+[.][^@ ]+$'
  email  : String(100);
  orders : Association to many Orders on orders.customer = $self;
  // Many-to-many, part 1: this customer's links to sales reps
  reps   : Association to many CustomerReps on reps.customer = $self;
}

// The order header: who, when, how much
entity Orders : cuid, managed {
  orderNo   : String(20) @mandatory;
  orderDate : Date;
  amount    : Amount;
  @assert.target
  currency  : Association to Currencies default 'EUR';
  @assert.range
  status    : OrderStatus default 'New';
  @assert.target
  customer  : Association to Customers;
  // Composition: the items are PART of the order. Delete the order, the items go too.
  items     : Composition of many OrderItems on items.order = $self;
  // Composition of one: each order has at most one shipment
  shipment  : Composition of one Shipments;
  // Composition of an aspect: CAP creates the entity Orders.notes for us
  notes     : Composition of many {
                key ID   : UUID;
                text     : String(500);
              };
}

// One line of an order: one product, how many, at what price
entity OrderItems : cuid {
  position  : Integer;
  product   : String(100) @mandatory;
  @assert.range: [1, 9999]
  quantity  : Integer;
  @assert.range: [0, 999999]
  unitPrice : Amount;
  netAmount : Amount = quantity * unitPrice;
  order     : Association to Orders;
}

// The shipment of one order. It only lives inside its order.
entity Shipments : cuid {
  carrier    : String(50);
  trackingNo : String(30);
  shippedOn  : Date;
}

// A person in our sales team
entity SalesReps : cuid {
  name      : String(100) @mandatory;
  customers : Association to many CustomerReps on customers.rep = $self;
}

// Many-to-many, part 2: the link entity. One row = one customer served by one rep.
entity CustomerReps : cuid {
  customer : Association to Customers;
  rep      : Association to SalesReps;
}

// A list of currencies, with a key we choose ourselves
entity Currencies {
  key code : String(3);
  name     : String(50);
}
```

- `default 'EUR'` still works. On an association, the default goes into the new column, `currency_code`.
- `@assert.target` refuses a currency code that isn't in the Currencies list, as it does for `customer` since Concept 9.

**Step 2.** Open `db/data/sales-Orders.csv`. In the first line (the header), change `currency` to `currency_code`. Change nothing else. The values `EUR` stay the same:

```csv
ID,orderNo,orderDate,amount,currency_code,status,customer_ID,createdAt,createdBy,modifiedAt,modifiedBy
```

Save both files. `cds watch` restarts.

**Common errors**

| What you see | Why |
| --- | --- |
| The terminal shows `table sales_Orders has no column named currency` | The CSV header still says `currency`. Change it to `currency_code` |
| `Artifact "Currencies" has not been found` | The `Currencies` entity from Concept 10 is missing, or its name is misspelled |

### The proof

Change 11a to send `currency_code`, and add the new requests:

```http
### 11a. A currency that doesn't exist: now refused
POST {{service}}/Orders
Content-Type: application/json

{
  "orderNo": "ORD-2026-101",
  "currency_code": "XYZ",
  "customer_ID": "c0000000-0000-4000-8000-000000000001"
}

### 11b. The orders of Acme Corp, by name, in one request
GET {{service}}/Orders?$filter=customer/name eq 'Acme Corp'&$select=orderNo

### 11c. An order with its currency
GET {{service}}/Orders(a0000000-0000-4000-8000-000000000001)?$select=orderNo&$expand=currency

### 11d. Two levels: Acme, its orders, and the items of each order
GET {{service}}/Customers(c0000000-0000-4000-8000-000000000001)?$select=name&$expand=orders($select=orderNo;$expand=items($select=product))
```

**Expected results** (tested with cds 10.2)

| Request | Status | What you see |
| --- | --- | --- |
| 11a | 400 Bad Request | `"Target with this key doesn't exist."` with `"target": "currency_code"`. XYZ isn't in Currencies |
| 11b | 200 OK | ORD-2026-001 and ORD-2026-003. One request, by name. This answers "which orders belong to Acme Corp?" |
| 11c | 200 OK | `"currency": { "code": "EUR", "name": "Euro" }`. The order now shows the currency's name |
| 11d | 200 OK | Acme Corp, then ORD-2026-001 with Wireless Keyboard and Ergonomic Mouse, then ORD-2026-003 with USB-C Hub and HDMI Cable 2m |

In 11d, a `;` separates the options inside the brackets: `$select=orderNo;$expand=items`.

**Your turn (5 minutes):** write a request that lists only the orders paid in euros, with `$filter=currency/name eq 'Euro'`. Then one that shows Global Logistics with its orders and their items.

### Behind the scenes

Run `cds compile db --to sql` and look at `sales_Orders`:

```sql
  currency_code NVARCHAR(3) DEFAULT 'EUR',
```

- The column is `currency_code`, not `currency_ID`, because the key of Currencies is `code`. `_ID` is not magic. Most of our keys are just called `ID`.
- Its type is `NVARCHAR(3)`, the same as `code`. A link column always copies the type of the key it points to.
- The `DEFAULT 'EUR'` moved to the new column.
- Still no `FOREIGN KEY`. `@assert.target` does the check in CAP's code. That's why 11a is a 400 from CAP, and not an error from the database.

While you're in the SQL, find the other link columns from today. Point to each one:

| Column | Table | Comes from |
| --- | --- | --- |
| `customer_ID` | `sales_Orders` | `customer : Association to Customers` (managed to-one) |
| `currency_code` | `sales_Orders` | `currency : Association to Currencies` (key not called ID) |
| `shipment_ID` | `sales_Orders`, the **parent** | `shipment : Composition of one Shipments` |
| `order_ID` | `sales_OrderItems`, the **child** | `order : Association to Orders` |
| `up__ID` | `sales_Orders_notes`, a table CAP made | `notes : Composition of many { ... }` |
| `customer_ID`, `rep_ID` | `sales_CustomerReps`, the link table | many-to-many |

`orders`, `items` and `customers` have no column. They have `on`, so they only search.

---

Next: Part C, `class-02-part-c-learner.md`.
