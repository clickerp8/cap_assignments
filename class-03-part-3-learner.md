# Class 3, Part 3 of 5: Choose columns, and a view with totals (Concepts 3 and 4)

You need: Part 2 done: `srv/report-service.cds` with ReportService (Customers, Orders, OrderItems), and requests up to 2c in `test-report.http`.

Copy each code block exactly. After each step, check the **Expected result** before you go on. If it doesn't match, look at **Common errors** under that step.

---

## Concept 3: Choose and rename columns

### The pain

Add and send:

```http
### 3-pain. The manager reads orders
GET {{report}}/Orders?$top=1
```

You see `createdBy`, `modifiedBy`, `currency_code` and `customer_ID`. The customer is a long ID. The manager asks: *"Why do I need to open the customer to see its name? Just put the name in the list."*

Yes, `$expand=customer` works. But the manager's app must then add it to every request, and the name comes back nested inside a `customer { }` block.

### The concept

- A projection can list **exactly the columns** it shows, inside `{ }`. Anything not in the list is hidden.
- `as` gives a column a **new name**.
- A **path** like `customer.name` follows a link and reads a field on the other side. In CDS, a path uses a dot `.`. In an OData address, it uses a slash `/`.

### The fix

Replace everything in `srv/report-service.cds` with:

```cds
using sales from '../db/schema';

// Read-only reports for the sales manager
service ReportService {

  // Customers without email and without the "who changed it" fields
  @readonly
  entity Customers as projection on sales.Customers
    excluding { email, createdBy, modifiedBy };

  // Only the columns the manager needs, with the customer name flat
  @readonly
  entity Orders as projection on sales.Orders {
    ID,
    orderNo,
    orderDate,
    amount,
    currency.code as currency,
    status,
    customer.name as customerName,
    customer,
    items
  };

  @readonly
  entity OrderItems as projection on sales.OrderItems;
}
```

What's new, in the Orders projection:

- `currency.code as currency`: follow the link to Currencies, take the code, and call it `currency`.
- `customer.name as customerName`: follow the link to Customers, take the name, and call it `customerName`. This is the line the manager asked for.
- `customer` stays in the list. `Customers` has `orders : Association to many Orders on orders.customer = $self`. That backlink needs a field called `customer` on the other side.
- `items` stays, so the manager can still `$expand` the items of an order.
- `createdAt`, `createdBy`, `modifiedAt` and `modifiedBy` are not in the list, so they are hidden.

Save the file.

### The proof

Add these requests:

```http
### 3a. Orders with the customer name as a flat field
GET {{report}}/Orders?$select=orderNo,amount,customerName

### 3b. Filter on the new field: all orders of Acme Corp
GET {{report}}/Orders?$filter=customerName eq 'Acme Corp'&$select=orderNo,amount
```

**Expected results**

| Request | Status | What you see |
| --- | --- | --- |
| 3a | 200 OK | 14 orders like `{ "orderNo": "ORD-2026-001", "amount": "1250.00", "customerName": "Acme Corp" }` |
| 3b | 200 OK | ORD-2026-001, ORD-2026-003 and ORD-2026-011 |
| 3-pain again | 200 OK | Only ID, orderNo, orderDate, amount, currency, status, customerName and customer_ID |

Compare 3b with the path filter from Class 2: `{{customer}}/Orders?$filter=customer/name eq 'Acme Corp'`. Same answer. Now the manager doesn't need to know the path.

**Your turn (3 minutes):** add `customer.city as city` to the Orders projection. Then list all orders from Berlin with `$filter=city eq 'Berlin'`.

### A third pain: what exactly did Acme Corp buy?

The manager asks: *"Show me Acme Corp, every order, and every item in each order. On one screen."*

That's three levels: customer, then orders, then items. `$expand` can go **inside** another `$expand`. Add and send:

```http
### 3c. One customer, its orders, and the items of each order
GET {{report}}/Customers(c0000000-0000-4000-8000-000000000001)?$select=name&$expand=orders($select=orderNo,amount;$expand=items($select=product,quantity,netAmount))
```

How to read it:

- `$expand=orders(...)`: bring the orders of this customer.
- Inside the brackets, options are separated with `;`, not `&`. `$select=orderNo,amount` picks the order columns.
- `$expand=items(...)` inside the orders bracket: for each order, bring its items too.

**Expected result:** 200 OK. Acme Corp, then 3 orders (ORD-2026-001, 003, 011), and inside each order its 2 items, for example `Wireless Keyboard, 5, 750.00`.

It works, because the report service still has the links: Customers has `orders`, and our Orders projection kept `items`.

But look at the answer: a **tree**, not a table. To get "how much did Acme Corp buy in total?", the manager has to add 1250 + 560 + 2000 by hand. Now picture 5 customers, or 5,000. That is the next pain, and Concept 4 fixes it.

**Common errors**

| You see | Why |
| --- | --- |
| `Target "ReportService.Orders" of "orders" is missing element "customer"` | You removed `customer` from the list. Customers' `orders` backlink needs it. Put it back |
| `"customername" not found` | Names are case-sensitive: `customerName` |
| A comma error on the last line | Each column ends with a comma, except the last one before `}` |

### Behind the scenes

`cds compile srv --to sql`, find `ReportService_Orders`:

```sql
CREATE VIEW ReportService_Orders AS SELECT
  Orders_0.ID,
  Orders_0.orderNo,
  Orders_0.orderDate,
  Orders_0.amount,
  Orders_0.currency_code AS currency,
  Orders_0.status,
  customer_1.name AS customerName,
  Orders_0.customer_ID
FROM (sales_Orders AS Orders_0 LEFT JOIN sales_Customers AS customer_1 ON Orders_0.customer_ID = customer_1.ID);
```

- The path `customer.name` became a **JOIN**: SQL's way of putting two tables side by side, matched on `customer_ID = ID`.
- `LEFT JOIN` keeps an order even if it has no customer. Its `customerName` is just empty.
- `currency.code` needed no join. The code is already in the order, in `currency_code`. CAP is smart about that.

---

## Concept 4: A view with totals

### The pain

The big question from the end of Class 2: *"What are the total sales per customer?"*

Try it with what we know. `GET {{report}}/Orders?$select=customerName,amount` gives 14 rows, one per order. The manager wants **5 rows**, one per customer, with a total. No query option we know so far adds rows together.

### The concept

- A **CDS view** is a named query: `select from` an entity, with the columns you want. It looks and works like an entity, but it stores nothing. It's calculated on every read.
- `group by` makes **one row per group**. `group by customer.ID` gives one row per customer.
- `count(ID)` counts the rows in each group. `sum(amount)` adds them up. These are called **aggregate functions**.
- A view needs a **key**. Here the key is the customer (and the currency, because you never add euros to rupees).

A projection shows the rows that are there. A view with `group by` makes new rows that weren't there before.

**Two ways to write a view.** You may see views written with the word `view`. In CAP, these mean exactly the same, and build the same SQL view and the same OData entity set:

```cds
entity SalesByCustomer as select from sales.Orders { ... };   // what we use
view   SalesByCustomer as select from sales.Orders { ... };   // same thing
```

We use `entity ... as select from`, like SAP's CAP documentation and samples do. Then everything in a service starts with `entity`: projections and views alike. From ABAP CDS? `define view` works here too, but `define` is optional.

### The fix, part 1: the view

Open `srv/report-service.cds`. Before the last `}`, add:

```cds
  // Total sales per customer
  @readonly
  entity SalesByCustomer as select from sales.Orders {
    key customer.ID   as customerID,
        customer.name as customerName : String(100),
    key currency.code as currency     : String(3),
        count(ID)     as orderCount   : Integer,
        cast(sum(amount) as Decimal(12, 2)) as totalSales
  } group by customer.ID, customer.name, currency.code;
```

Line by line:

- `select from sales.Orders`: start from all orders.
- `key customer.ID as customerID`: one key part per customer.
- `customer.name as customerName : String(100)`: the name, with its type.
- `count(ID) as orderCount : Integer`: how many orders.
- `cast(sum(amount) as Decimal(12, 2)) as totalSales`: add up the amounts, and keep it a decimal with 2 places.
- `group by ...`: every field that is not inside `count` or `sum` must be in the `group by`.

Save. **It fails.** The terminal shows:

```text
[ERROR] srv/report-service.cds: Add "@cds.redirection.target" to either "ReportService.Orders"
or "ReportService.SalesByCustomer" to select the entity as redirection target for "sales.Orders"
in this service; can't auto-redirect "ReportService.Customers:orders" otherwise
```

### Why it fails, and the fix, part 2

Read the error slowly. `Customers` has a link `orders`. In the report service, that link must point to something built on `sales.Orders`. Now there are **two** such things: `Orders` and `SalesByCustomer`. CAP doesn't guess. It asks you to choose.

`@cds.redirection.target` says: *"I am the real Orders in this service. Links to orders point to me."*

Add it above the Orders projection:

```cds
  @readonly
  @cds.redirection.target
  entity Orders as projection on sales.Orders {
```

Save. The error is gone.

### The proof, and a new pain

```http
### 4a. Total sales per customer
GET {{report}}/SalesByCustomer
```

| customerName | orderCount | totalSales |
| --- | --- | --- |
| Acme Corp | 3 | 3810.00 |
| Global Logistics | **3** | **27520.50** |
| Starlight Retail | 3 | 9455.00 |
| Nordic Foods | 2 | 2870.00 |
| Sunrise Pharma | 3 | 7035.50 |

Five rows, one per customer. It works.

But look at Global Logistics. 27,520.50. Remember ORD-2026-013? 12,800 euros, **Cancelled**. A cancelled order is not a sale. Our report is wrong by 12,800.

### The fix, part 3: leave out cancelled orders

Add a `where` line, before `group by`. `where` filters the orders **before** they are grouped, like `$filter`, but built into the view.

Replace everything in `srv/report-service.cds` with:

```cds
using sales from '../db/schema';

// Read-only reports for the sales manager
service ReportService {

  // Customers without email and without the "who changed it" fields
  @readonly
  entity Customers as projection on sales.Customers
    excluding { email, createdBy, modifiedBy };

  // Only the columns the manager needs, with the customer name flat
  @readonly
  @cds.redirection.target
  entity Orders as projection on sales.Orders {
    ID,
    orderNo,
    orderDate,
    amount,
    currency.code as currency,
    status,
    customer.name as customerName,
    customer,
    items
  };

  @readonly
  entity OrderItems as projection on sales.OrderItems;

  // Total sales per customer
  @readonly
  entity SalesByCustomer as select from sales.Orders {
    key customer.ID   as customerID,
        customer.name as customerName : String(100),
    key currency.code as currency     : String(3),
        count(ID)     as orderCount   : Integer,
        cast(sum(amount) as Decimal(12, 2)) as totalSales
  } where status <> 'Cancelled'
    group by customer.ID, customer.name, currency.code;
}
```

### The proof

```http
### 4a. Total sales per customer
GET {{report}}/SalesByCustomer

### 4b. Our top 3 customers
GET {{report}}/SalesByCustomer?$orderby=totalSales desc&$top=3&$select=customerName,totalSales

### 4c. Customers who bought more than 5000
GET {{report}}/SalesByCustomer?$filter=totalSales gt 5000&$select=customerName,totalSales
```

**Expected results**

| Request | Status | What you see |
| --- | --- | --- |
| 4a | 200 OK | Global Logistics now has **2** orders and **14720.50**. The other four rows are the same |
| 4b | 200 OK | Global Logistics 14720.50, Starlight Retail 9455.00, Sunrise Pharma 7035.50 |
| 4c | 200 OK | The same three customers |

4b and 4c show the best part: **a view is an entity**. All of Concept 1 works on it: `$filter`, `$orderby`, `$top`, `$select`.

And it's still read-only. Try a POST to SalesByCustomer: 405.

### Optional: the same thing with the word `view` (5 minutes)

Learners who know ABAP CDS often ask to see a view written with `view`. Add this before the last `}` of `srv/report-service.cds`:

```cds
  // Written with "view": works exactly like "entity ... as select from"
  @readonly
  view LargeOrders as select from sales.Orders {
    key ID,
        orderNo,
        customer.name as customerName : String(100),
        amount,
        status
  } where amount >= 5000 and status <> 'Cancelled';
```

```http
### 4d. Orders of 5000 or more, not cancelled
GET {{report}}/LargeOrders
```

**Expected result:** 200 OK, 2 orders: ORD-2026-002 (Global Logistics, 8400.50) and ORD-2026-007 (Global Logistics, 6320.00). ORD-2026-013 (12800, Cancelled) is left out.

In `cds compile srv --to sql` it is a `CREATE VIEW ReportService_LargeOrders`, exactly like the ones written with `entity`. No redirection error, because `Orders` already has `@cds.redirection.target`. LargeOrders is not part of the final project, so you can delete it again.

**Common errors**

| You see | Why |
| --- | --- |
| `Add "@cds.redirection.target" to either ...` | Two entities in the service come from `sales.Orders`. Mark the real one, the projection `Orders` |
| You left a field out of `group by`, and it still works | SQLite is forgiving. SAP HANA is not: it refuses the view when we deploy later. Every field outside `count` and `sum` must be in `group by` |
| `4c` returns an empty list | You wrote `sum(amount) as totalSales : Decimal(12, 2)` instead of `cast(sum(amount) as Decimal(12, 2)) as totalSales`. On SQLite, a filter on an uncast sum compares a number with text, and nothing matches. Always `cast` a sum of decimals |
| `where` gives a syntax error | `where` comes after the `}` and before `group by` |

### Behind the scenes

`cds compile srv --to sql`, find `ReportService_SalesByCustomer`:

```sql
CREATE VIEW ReportService_SalesByCustomer AS SELECT
  Orders_0.customer_ID AS customerID,
  customer_1.name AS customerName,
  Orders_0.currency_code AS currency,
  count(Orders_0.ID) AS orderCount,
  sum(Orders_0.amount) AS totalSales
FROM (sales_Orders AS Orders_0 LEFT JOIN sales_Customers AS customer_1 ON Orders_0.customer_ID = customer_1.ID)
WHERE Orders_0.status <> 'Cancelled'
GROUP BY Orders_0.customer_ID, customer_1.name, Orders_0.currency_code;
```

Almost word for word what you wrote in CDS. Three things to notice:

- The path `customer.name` became a JOIN again.
- `where` runs first, then `group by`, then `count` and `sum`. Order of work: filter, group, add up.
- No new table. Every read runs this query on today's data. Add an order, and the total changes at once.


---

Next: [Part 4](class-03-part-4-learner.md): More views: by month, top products, joins and calculated fields (Concept 5).
