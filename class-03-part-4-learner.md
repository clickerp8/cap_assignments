# Class 3, Part 4 of 5: More views: by month, top products, joins and calculated fields (Concept 5)

You need: Part 3 done: ReportService with the Orders projection (`@cds.redirection.target`) and the SalesByCustomer view.

Copy each code block exactly. After each step, check the **Expected result** before you go on. If it doesn't match, look at **Common errors** under that step.

---

## Concept 5: More views

### The pain

The manager is happy, and asks for more: *"Now show me sales per month. And which 5 products sell best?"*

Sales per month: we need the month from `orderDate`. Products: the product is on the **items**, not on the order. And "the best 5" needs sorting and a limit, every time.

### The concept

- CDS has **functions** for dates: `year(orderDate)` gives 2026, `month(orderDate)` gives 10 for October.
- A path also works in `where`. In a view on OrderItems, `where order.status <> 'Cancelled'` follows the link to the order and checks its status.
- A view can select **from another view**. Build small steps, then stack them.
- `order by ... desc` and `limit 5` inside a view: the view always gives the top 5, sorted.

### The fix

Replace everything in `srv/report-service.cds` with the final version:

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
  @cds.redirection.target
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

  // Total sales per month
  @readonly
  entity SalesByMonth as select from sales.Orders {
    key year(orderDate)  as year       : Integer,
    key month(orderDate) as month      : Integer,
    key currency.code    as currency   : String(3),
        count(ID)        as orderCount : Integer,
        cast(sum(amount) as Decimal(12, 2)) as totalSales
  } where status <> 'Cancelled'
    group by year(orderDate), month(orderDate), currency.code;

  // Quantity and revenue per product
  @readonly
  entity ProductSales as select from sales.OrderItems {
    key product,
        sum(quantity) as quantity   : Integer,
        count(ID)     as orderLines : Integer,
        cast(sum(netAmount) as Decimal(12, 2)) as revenue
  } where order.status <> 'Cancelled'
    group by product;

  // The 5 best-selling products, by revenue
  @readonly
  entity TopProducts as select from ProductSales {
    key product,
        quantity,
        revenue
  } order by revenue desc
    limit 5;
}
```

What's new:

- **SalesByMonth** groups by `year(orderDate)` and `month(orderDate)`. Both are keys: one row per year and month.
- **ProductSales** starts from `sales.OrderItems`. `sum(netAmount)` adds up the calculated field from Class 2. `where order.status <> 'Cancelled'` leaves out the items of ORD-2026-013.
- **TopProducts** selects from `ProductSales`, sorts by revenue, and keeps 5.
- `@cds.redirection.target` is now on `OrderItems` too. `ProductSales` and `TopProducts` both come from `sales.OrderItems`, so CAP needs to know which one is the real one. Same error, same fix as Concept 4.

Save.

### The proof

```http
### 5a. Total sales per month
GET {{report}}/SalesByMonth

### 5b. Quantity and revenue per product
GET {{report}}/ProductSales?$orderby=revenue desc

### 5c. The 5 best-selling products
GET {{report}}/TopProducts
```

**Expected results**

5a, sales per month:

| year | month | orderCount | totalSales |
| --- | --- | --- | --- |
| 2026 | 10 | 10 | 30481.00 |
| 2026 | 11 | 2 | 4380.00 |
| 2026 | 12 | 1 | 3030.00 |

November shows 2 orders, not 3. The cancelled ORD-2026-013 is left out.

5c, the top 5 products:

| product | quantity | revenue |
| --- | --- | --- |
| Laptop 14in | 6 | 8700.00 |
| Office Chair | 10 | 6400.00 |
| Monitor 27in | 9 | 4455.00 |
| Docking Station | 10 | 2500.00 |
| Wireless Keyboard | 15 | 2250.00 |

Office Chair shows 10, not 30. The 20 chairs of the cancelled order are left out.

5b lists 20 products. Laptop 14in comes first with 8700.00, HDMI Cable 2m comes last with 200.00.

**Your turn (5 minutes):** the manager wants the top 3 products by **quantity**, not revenue. Use OData on `ProductSales`, no new view: `$orderby=quantity desc&$top=3`.

   <details><summary>Answer</summary>

   Cable Organizer 25, then Ergonomic Mouse 20 and Laptop Stand 20.

   </details>

**Common errors**

| You see | Why |
| --- | --- |
| `Add "@cds.redirection.target" to one of "ReportService.OrderItems", ...` | `@cds.redirection.target` is missing on the OrderItems projection |
| `Artifact "sales.ProductSales" has not been found` | Inside a service, write `select from ProductSales`, not `sales.ProductSales`. It lives in the service, not in `db` |
| Office Chair shows 30 | The `where order.status <> 'Cancelled'` line is missing in ProductSales |

### Behind the scenes

`cds compile srv --to sql`, find these two:

```sql
CREATE VIEW ReportService_SalesByMonth AS SELECT
  cast(strftime('%Y', Orders_0.orderDate) as Integer) AS year,
  cast(strftime('%m', Orders_0.orderDate) as Integer) AS month,
  ...

CREATE VIEW ReportService_ProductSales AS SELECT
  OrderItems_0.product,
  sum(OrderItems_0.quantity) AS quantity,
  count(OrderItems_0.ID) AS orderLines,
  sum(OrderItems_0.quantity * OrderItems_0.unitPrice) AS revenue
FROM (sales_OrderItems AS OrderItems_0 LEFT JOIN sales_Orders AS order_1 ON OrderItems_0.order_ID = order_1.ID)
WHERE order_1.status <> 'Cancelled'
GROUP BY OrderItems_0.product;
```

- `year()` and `month()` became `strftime`, SQLite's date function. On SAP HANA, CAP writes HANA's own function instead. **You write CDS once. CAP speaks each database's language.**
- `sum(netAmount)` became `sum(quantity * unitPrice)`. The calculated field from Class 2 is not stored, so CAP puts the formula in.
- `TopProducts` reads from `ReportService_ProductSales`: a view on a view, with `ORDER BY revenue DESC LIMIT 5`.

### Part 2: an explicit join and calculated fields

The manager has one more wish: *"One list of all orders, not cancelled. Show the customer's name and country, the VAT at 19 percent, the gross amount, and if it's a small, medium or large order."*

Two new ideas:

- A **join** puts two entities side by side, matched on a key. So far, CAP built every join for us from a path like `customer.name`. You can also write it yourself: `select from sales.Orders as o inner join sales.Customers as c on o.customer.ID = c.ID`. `o` and `c` are short names, called **aliases**.
- A **calculated field** in a view is a field worked out from other fields, on every read: `o.amount * 0.19`. `case when ... then ... else ... end` picks a value by rule, like IF in Excel.

**Inner join** means: only orders that have a customer. An order without a customer is left out. A path like `customer.name` makes a **left join**: it keeps the order, with an empty name.

Open `srv/report-service.cds`. Before the last `}`, add:

```cds
  // One row per order: an explicit join, and calculated fields
  @readonly
  entity OrderOverview as select from sales.Orders as o
    inner join sales.Customers as c on o.customer.ID = c.ID {
    key o.ID,
        o.orderNo,
        o.orderDate,
        c.name    as customerName : String(100),
        c.country as country      : String(50),
        o.amount,
        cast(round(o.amount * 0.19, 2) as Decimal(12, 2))            as vat,
        cast(o.amount + round(o.amount * 0.19, 2) as Decimal(12, 2)) as grossAmount,
        case when o.amount >= 5000 then 'Large'
             when o.amount >= 2000 then 'Medium'
             else 'Small' end                                     as orderSize : String(10)
  } where o.status <> 'Cancelled';
```

Line by line:

- `as o`, `as c`: short names. Every field then says where it comes from: `o.amount`, `c.name`.
- `on o.customer.ID = c.ID`: the matching rule. The order's customer ID equals the customer's ID.
- `round(o.amount * 0.19, 2)`: the VAT, rounded to cents.
- `o.amount + round(...)`: the gross amount, the net amount plus the VAT.
- `case when ... end as orderSize`: 5,000 or more is Large, 2,000 or more is Medium, the rest is Small. The first rule that matches wins.
- No `group by` here: one row per order. A view doesn't need totals to be useful.

Save. No redirection error this time: `Orders` already has `@cds.redirection.target` from Concept 4.

Add and send:

```http
### 5d. One row per order, with VAT, gross amount and size
GET {{report}}/OrderOverview?$select=orderNo,customerName,amount,vat,grossAmount,orderSize&$orderby=amount desc

### 5e. Only the large orders
GET {{report}}/OrderOverview?$filter=orderSize eq 'Large'&$select=orderNo,customerName,grossAmount
```

**Expected results**

| Request | Status | What you see |
| --- | --- | --- |
| 5d | 200 OK | 13 orders, no ORD-2026-013. On top: ORD-2026-002, Global Logistics, amount 8400.50, vat 1596.10, grossAmount 9996.60, Large |
| 5e | 200 OK | ORD-2026-002 (9996.60) and ORD-2026-007 (7520.80), both Global Logistics |

Check one by hand: ORD-2026-011 is 2,000. VAT 380.00, gross 2,380.00, Medium.

**Common errors**

| You see | Why |
| --- | --- |
| `Element "c" has not been found` | The alias is missing. It must be `inner join sales.Customers as c on ...` |
| A sum like 9996.59 instead of 9996.60 | You wrote `o.amount * 1.19`. SQLite calculates with floating numbers and can lose a cent. Round the VAT first, then add it |
| Big orders show `Medium` | The `case` rules are in the wrong order. The first rule that matches wins, so put the biggest limit first |

### Behind the scenes, part 2

`cds compile srv --to sql`, find `ReportService_OrderOverview`:

```sql
CREATE VIEW ReportService_OrderOverview AS SELECT
  o_0.ID,
  o_0.orderNo,
  o_0.orderDate,
  c_1.name AS customerName,
  c_1.country AS country,
  o_0.amount,
  CAST(round(o_0.amount * 0.19, 2) AS REAL_DECIMAL(12, 2)) AS vat,
  CAST(o_0.amount + round(o_0.amount * 0.19, 2) AS REAL_DECIMAL(12, 2)) AS grossAmount,
  CASE WHEN o_0.amount >= 5000 THEN 'Large' WHEN o_0.amount >= 2000 THEN 'Medium' ELSE 'Small' END AS orderSize
FROM (sales_Orders AS o_0 INNER JOIN sales_Customers AS c_1 ON o_0.customer_ID = c_1.ID)
WHERE o_0.status <> 'Cancelled';
```

- Your `inner join` is here as written. Compare it with the `LEFT JOIN` CAP made from the path in SalesByCustomer.
- `o.customer.ID` became `o_0.customer_ID`: the path to the key is just the foreign key column.
- The calculated fields are formulas in the SELECT. Nothing is stored.

**Path or explicit join?** Use a path when you follow an association that exists: it's shorter, and CAP writes the join. Write the join yourself when there is no association between the two entities, or when you need an inner join.


---

Next: [Part 5](class-03-part-5-learner.md): $apply, the final project, homework and glossary (Concept 6 and Part C).
