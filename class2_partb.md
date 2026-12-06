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

