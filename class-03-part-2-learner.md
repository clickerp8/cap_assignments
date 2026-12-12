# Class 3, Part 2 of 5: OData fundamentals, query options and a second service (Step 6, Concepts 1 and 2)

You need: the `sales-reports` project from Part 1 running, with 14 orders and `test-report.http`. Stuck? Unzip `class-03-starter.zip`, run `npm install` and `cds watch`.

Copy each code block exactly. After each step, check the **Expected result** before you go on. If it doesn't match, look at **Common errors** under that step.

---

## Step 6: OData fundamentals: what CAP built for us

**Goal:** understand what a service really is, before we use it all day.

### The concept

- **OData** is a standard way to read and change data over the web, with normal web addresses. SAP uses it everywhere: Fiori apps, S/4HANA APIs, and CAP. We use **version 4** (V4).
- A **service** is what you put in `srv/`. Every entity inside a `service { }` is **exposed**: it gets a web address. An entity that is only in `db/` has no address at all.
- Every OData service has two special addresses:
  - the **service document**, the address of the service itself. It lists the **entity sets**: the lists you can read, like `Orders`.
  - **`$metadata`**, the full description of the service: every entity, every field, its type, its key, and its links. Fiori apps and other tools read it first, to know what they can ask for.

### Try it

Add these two requests at the top of `test-report.http`, under request 0, and send them:

```http
### 0a. The service document: the list of entity sets
GET {{customer}}/

### 0b. $metadata: the full description of the service
GET {{customer}}/$metadata
```

**Expected results**

| Request | Status | What you see |
| --- | --- | --- |
| 0a | 200 OK | JSON with `"value": [ { "name": "Customers", "url": "Customers" }, ... ]`: Customers, Orders, Currencies, OrderItems |
| 0b | 200 OK | XML that starts with `<edmx:Edmx Version="4.0">`. This is the EDMX document |

### How CAP generates OData V4 from CDS

You never wrote `$metadata`. CAP wrote it from your CDS. Find `<EntityType Name="Orders">` in the answer of 0b:

```xml
<EntityType Name="Orders">
  <Key>
    <PropertyRef Name="ID"/>
  </Key>
  <Property Name="ID" Type="Edm.Guid" Nullable="false"/>
  <Property Name="orderNo" Type="Edm.String" MaxLength="20"/>
  <Property Name="orderDate" Type="Edm.Date"/>
  <Property Name="amount" Type="Edm.Decimal" Precision="10" Scale="2"/>
  <NavigationProperty Name="currency" Type="CustomerService.Currencies">
    <ReferentialConstraint Property="currency_code" ReferencedProperty="code"/>
  </NavigationProperty>
  <Property Name="currency_code" Type="Edm.String" MaxLength="3" DefaultValue="EUR"/>
  <Property Name="status" Type="Edm.String" MaxLength="20" DefaultValue="New"/>
  <NavigationProperty Name="customer" Type="CustomerService.Customers" Partner="orders">
    <ReferentialConstraint Property="customer_ID" ReferencedProperty="ID"/>
  </NavigationProperty>
  <Property Name="customer_ID" Type="Edm.Guid"/>
  <NavigationProperty Name="items" Type="Collection(CustomerService.OrderItems)" Partner="order">
    <OnDelete Action="Cascade"/>
  </NavigationProperty>
</EntityType>
```

(The `createdAt`, `createdBy`, `modifiedAt` and `modifiedBy` lines are left out here.)

Put it next to your `schema.cds`. Every line comes from something you wrote:

| You wrote in CDS | CAP wrote in `$metadata` |
| --- | --- |
| `service CustomerService` | The service at `/odata/v4/customer`, with an `EntityContainer` |
| `entity Orders as projection on ...` inside the service | An `EntitySet` (the list) and an `EntityType` (the shape of one row) |
| `cuid` | `<Key>` with `ID`, type `Edm.Guid` |
| `String(20)` | `Edm.String`, `MaxLength="20"` |
| `Date` | `Edm.Date` |
| `Amount`, our `Decimal(10, 2)` | `Edm.Decimal`, `Precision="10" Scale="2"`. The custom type is gone, only the real type is left |
| `default 'New'` | `DefaultValue="New"` |
| `Association to Customers` | A `NavigationProperty` called `customer`, plus the column `customer_ID` |
| `Composition of many OrderItems` | A `NavigationProperty` to a `Collection`, with `OnDelete Action="Cascade"` |

You can see the same document without running anything:

```bash
cds compile srv --to edmx
```

**One more address:** the browser page `http://localhost:4004` is not OData. It's CAP's own index page, a list of links to your services. Each `$metadata` link on it opens the document above.

**Common errors**

| You see | Why |
| --- | --- |
| 0a gives 404 | The address must end with a `/`: `{{customer}}/` |
| 0b opens a download instead of showing XML in the browser | Some browsers download XML. Use `test.http`, or open the file you downloaded |

---

## Concept 1: OData query options

### The pain

The manager asks: *"Show me only the shipped orders over 3,000. Biggest first. Just the order number, the amount, and the customer name."*

Look at the answer of request 0. Fourteen orders, eleven fields each. To answer the manager, you would copy everything into Excel, filter, sort, and delete columns. Every single time.

### The concept

**OData query options** are short instructions you add to the address, after a `?`. They tell the service which rows, which fields, and in which order. Every option starts with `$`.

| Option | What it does | Example |
| --- | --- | --- |
| `$filter` | Only the rows that match a condition | `$filter=status eq 'Shipped'` |
| `$select` | Only these fields | `$select=orderNo,amount` |
| `$orderby` | Sort the rows. Add `desc` for biggest first | `$orderby=amount desc` |
| `$top` | Only the first N rows | `$top=5` |
| `$skip` | Skip the first N rows | `$skip=5` |
| `$count=true` | Also tell me how many rows match | `$count=true` |
| `$expand` | Include linked records (from Class 2) | `$expand=customer` |

Join several options with `&`.

The words inside `$filter`:

| Word | Means | Example |
| --- | --- | --- |
| `eq` | equals | `status eq 'Shipped'` |
| `ne` | not equal | `status ne 'Cancelled'` |
| `gt`, `ge` | greater than, greater or equal | `amount gt 3000` |
| `lt`, `le` | less than, less or equal | `amount le 1000` |
| `and`, `or` | both, either | `status eq 'New' or status eq 'Confirmed'` |
| `contains(field,'text')` | the text is somewhere in the field | `contains(name,'Retail')` |
| `startswith(field,'text')` | the field starts with the text | `startswith(name,'S')` |

Text goes in single quotes: `'Shipped'`. Numbers don't: `3000`.

### The fix

No code change today. The service already understands all of this. We only write better requests.

#### Step 1: one option at a time

Learn each option on its own first. Add these requests to `test-report.http` and send them one by one. Before each send, say what you expect.

```http
### 1.1 $filter: only the shipped orders
GET {{customer}}/Orders?$filter=status eq 'Shipped'

### 1.2 $select: only two fields
GET {{customer}}/Orders?$select=orderNo,amount

### 1.3 $orderby: biggest amount first
GET {{customer}}/Orders?$orderby=amount desc&$select=orderNo,amount

### 1.4 $top: only the first 3 orders
GET {{customer}}/Orders?$top=3&$select=orderNo

### 1.5 $skip: skip the first 12 orders
GET {{customer}}/Orders?$skip=12&$select=orderNo

### 1.6 $count: the rows, plus how many there are
GET {{customer}}/Orders?$count=true&$select=orderNo

### 1.7 /$count: only the number
GET {{customer}}/Orders/$count

### 1.8 $expand: bring the customer of each order
GET {{customer}}/Orders?$expand=customer($select=name)&$select=orderNo&$top=2

### 1.9 $filter with gt: orders over 5000
GET {{customer}}/Orders?$filter=amount gt 5000&$select=orderNo,amount

### 1.10 $filter with ne: every order that is not New
GET {{customer}}/Orders?$filter=status ne 'New'&$select=orderNo,status

### 1.11 $filter with or: Confirmed or Cancelled
GET {{customer}}/Orders?$filter=status eq 'Confirmed' or status eq 'Cancelled'&$select=orderNo,status

### 1.12 $filter with contains: customers with "Retail" in the name
GET {{customer}}/Customers?$filter=contains(name,'Retail')&$select=name

### 1.13 $filter on a date: orders from 1 November on
GET {{customer}}/Orders?$filter=orderDate ge 2026-11-01&$select=orderNo,orderDate
```

**Expected results** (tested with cds 10.2)

| Request | What you see |
| --- | --- |
| 1.1 | 5 orders: ORD-2026-002, 005, 007, 009, 012. All fields |
| 1.2 | All 14 orders, each with only `ID`, `orderNo` and `amount` |
| 1.3 | 14 orders, from ORD-2026-013 (12800.00) down to ORD-2026-003 (560.00) |
| 1.4 | ORD-2026-001, 002, 003 |
| 1.5 | ORD-2026-013 and 014 (the last 2) |
| 1.6 | `"@odata.count": 14`, then all 14 rows |
| 1.7 | Just the number `14`. No JSON around it |
| 1.8 | ORD-2026-001 with `"customer": { "name": "Acme Corp" }`, ORD-2026-002 with Global Logistics |
| 1.9 | 3 orders: ORD-2026-002, 007, 013 |
| 1.10 | 7 orders: Shipped, Confirmed and Cancelled ones |
| 1.11 | ORD-2026-013 (Cancelled) and ORD-2026-014 (Confirmed) |
| 1.12 | Starlight Retail |
| 1.13 | 4 orders: ORD-2026-011, 012, 013, 014. A date has no quotes: `2026-11-01` |

Notice in 1.3: the cancelled order ORD-2026-013 is the biggest. Remember it for Concept 4.

#### Step 2: combine them

Now answer the manager. Join the options with `&`. Add these requests:

```http
### 1a. Shipped orders over 3000, biggest first, with the customer name
GET {{customer}}/Orders?$filter=status eq 'Shipped' and amount gt 3000&$orderby=amount desc&$select=orderNo,amount&$expand=customer($select=name)

### 1b. How many orders are there? (count only, no rows)
GET {{customer}}/Orders?$count=true&$top=0

### 1c. Page 2: orders 6 to 10, newest first
GET {{customer}}/Orders?$orderby=orderDate desc&$top=5&$skip=5&$select=orderNo,orderDate

### 1d. Customers whose name starts with S
GET {{customer}}/Customers?$filter=startswith(name,'S')&$select=name
```

Read 1a slowly, piece by piece: **filter** shipped and over 3000, **order by** amount biggest first, **select** two fields, **expand** the customer but only its name.

### The proof

**Expected results** (tested with cds 10.2)

| Request | Status | What you see |
| --- | --- | --- |
| 1a | 200 OK | 4 orders: ORD-2026-002 (8,400.50, Global Logistics), ORD-2026-007 (6,320.00, Global Logistics), ORD-2026-005 (4,100.00, Starlight Retail), ORD-2026-009 (3,260.00, Sunrise Pharma) |
| 1b | 200 OK | `"@odata.count": 14` and an empty `value` list |
| 1c | 200 OK | ORD-2026-009, 008, 007, 006, 005 |
| 1d | 200 OK | Starlight Retail and Sunrise Pharma |

You will see `ID` in every answer, even when you didn't select it. OData always sends the key, so each row can be found again.

**Your turn (5 minutes):**

1. All customers in India, only name and city.

   <details><summary>Answer</summary>

   `$filter=country eq 'India'&$select=name,city`. Starlight Retail and Sunrise Pharma.

   </details>
2. Orders between 1,000 and 3,000, smallest first.

   <details><summary>Answer</summary>

   `$filter=amount ge 1000 and amount le 3000&$orderby=amount`. Five orders, from ORD-2026-001 to ORD-2026-004.

   </details>

**Common errors**

| You see | Why |
| --- | --- |
| 400, `Property "Status" does not exist in "CustomerService.Orders"` | Field names are case-sensitive. It's `status`, not `Status` |
| 400, `Property "Shipped" does not exist` | Text needs single quotes: `status eq 'Shipped'`. Without them, OData thinks `Shipped` is a field |
| 400, `Parsing URL failed ... but ">" found` | OData uses words, not symbols: `gt`, not `>` |
| Only the first option works | Options are joined with `&`, not with a second `?` |

### Behind the scenes

CAP turns every query option into SQL. Stop `cds watch` (Ctrl+C) and start it with the SQL log:

```bash
DEBUG=sql cds watch
```

On Windows Command Prompt: `set DEBUG=sql` and then `cds watch`. In PowerShell: `$env:DEBUG="sql"` and then `cds watch`.

Send 1a again and look at the terminal:

| OData | SQL |
| --- | --- |
| `$filter=status eq 'Shipped' and amount gt 3000` | `WHERE status = ? and amount > ?` |
| `$orderby=amount desc` | `ORDER BY amount DESC` |
| `$select=orderNo,amount` | `SELECT orderNo, amount, ID` |
| `$top=5&$skip=5` | `LIMIT 5 OFFSET 5` |

The database does the work. Only the matching rows travel to your browser. That's why this is fast, even with a million orders.

Stop and start `cds watch` normally again before Concept 2.

### One more idea: batch requests (concept)

So far, every request is one trip from the browser to the server and back. A Fiori screen often needs five or ten reads at the same time: the orders, the totals, the top products. Ten trips are slow, especially on a weak network.

A **batch request** packs several requests into **one** HTTP request. It goes to the special address `$batch`, always with `POST`. The server runs each request inside, and sends back one answer with all the results.

Add and send:

```http
### 1e. A batch: two reads in one HTTP request
POST {{report}}/$batch
Content-Type: application/json

{
  "requests": [
    { "id": "1", "method": "GET", "url": "SalesByCustomer?$top=2" },
    { "id": "2", "method": "GET", "url": "TopProducts?$top=3" }
  ]
}
```

This request uses `{{report}}`, which we create in Concept 2. Send it after Concept 2, or just look at it now.

**Expected result:** `200 OK` and one answer with a `responses` list. Response `"id": "1"` has status 200 and Acme Corp and Global Logistics. Response `"id": "2"` has status 200 and the first 3 top products.

What to remember:

- Each request inside has an `id`, so you can match each answer to its request.
- The `url` inside is relative to the service: `SalesByCustomer`, not the full address.
- **You rarely write batches by hand.** Fiori elements apps send them for you, all the time. When you open the browser's developer tools in Class 4, you will see `$batch` calls everywhere. Now you know what they are.
- A batch can also hold changes (POST, PATCH, DELETE). Changes can be grouped so they succeed or fail together. We use that later.
- OData also has an older batch format, `multipart/mixed`, with text boundaries. SAP UI5 and many SAP systems still use it. CAP understands both.

---

## Concept 2: A second service, read-only

### The pain

The manager says: *"I want my own app. I must not see customer emails. That's private. And I must never delete anything by mistake."*

Today the manager would use `CustomerService`. Add and send these two requests:

```http
### 2-pain-a. The manager reads customers: emails and "who changed it" are visible
GET {{customer}}/Customers?$top=1

### 2-pain-b. The manager deletes Nordic Foods by mistake
DELETE {{customer}}/Customers(c0000000-0000-4000-8000-000000000004)
```

| Request | What you see |
| --- | --- |
| 2-pain-a | `"email": "orders@acme.example"`, `"createdBy": "admin"`, `"modifiedBy": "admin"` |
| 2-pain-b | `204 No Content`. Nordic Foods is gone. Anyone who can read can also delete |

(Save any file to restart `cds watch` and get Nordic Foods back.)

### The concept

- A **service** is one door into your data. One app can have **many services**, one for each kind of user. The data stays in one place. Only the door changes.
- A **projection** is a window on an entity. You choose what the window shows. `excluding { ... }` hides fields.
- `@readonly` makes an entity read-only. CAP refuses create, change and delete with `405 Method Not Allowed`.

### The fix

In the `srv` folder, create a new file `report-service.cds`:

```cds
using sales from '../db/schema';

// Read-only reports for the sales manager
service ReportService {

  // Customers without email and without the "who changed it" fields
  @readonly
  entity Customers as projection on sales.Customers
    excluding { email, createdBy, modifiedBy };

  @readonly
  entity Orders as projection on sales.Orders;

  @readonly
  entity OrderItems as projection on sales.OrderItems;
}
```

What's new:

- `service ReportService` is a second door. CAP serves it at `/odata/v4/report`. CAP takes the name, removes `Service`, and uses lower case.
- `excluding { email, createdBy, modifiedBy }` hides three fields.
- `@readonly` above each entity: read yes, write no.
- `CustomerService` doesn't change. The sales team still uses it to create and change orders.

Save the file.

**Expected result:** the terminal shows `serving ReportService { at: [ '/odata/v4/report' ] }`. The browser page at `localhost:4004` now lists two services.

### The proof

Add these requests:

```http
### 2a. Report customers: no email, no createdBy, no modifiedBy
GET {{report}}/Customers

### 2b. Try to create a customer through the report service (refused: 405)
POST {{report}}/Customers
Content-Type: application/json

{ "name": "Test Ltd" }

### 2c. Try to delete a customer through the report service (refused: 405)
DELETE {{report}}/Customers(c0000000-0000-4000-8000-000000000004)
```

**Expected results**

| Request | Status | What you see |
| --- | --- | --- |
| 2a | 200 OK | 5 customers with ID, createdAt, modifiedAt, city, country and name. No email, no createdBy, no modifiedBy |
| 2b | 405 Method Not Allowed | `"Entity \"ReportService.Customers\" is read-only"`, code `ENTITY_IS_READ_ONLY` |
| 2c | 405 Method Not Allowed | The same message. Nordic Foods is safe |

Now open `{{customer}}/Customers?$top=1` again. The email is still there. Same data, two doors, two different views.

**Common errors**

| You see | Why |
| --- | --- |
| `Can't find local module '../db/schemas'` | The `using` line is wrong. It must be `using sales from '../db/schema';` |
| The email still shows, and there is no error | A typo inside `excluding`, like `emial`. CAP skips names it doesn't know, without a warning. Check the spelling |
| The report service isn't listed | The file is not in the `srv` folder, or isn't saved |
| `/report` works, but `/customer` now gives 404 `Cannot GET /odata/v4/customer/...` | You pasted ReportService into `customer-service.cds`, over CustomerService. Keep two files: `customer-service.cds` (from Part A) and a new `report-service.cds` |

### Behind the scenes

Run:

```bash
cds compile srv --to sql
```

Find `ReportService_Customers`. It's a **view**, a saved query, not a new table:

```sql
CREATE VIEW ReportService_Customers AS SELECT
  Customers_0.ID,
  Customers_0.createdAt,
  Customers_0.modifiedAt,
  Customers_0.city,
  Customers_0.country,
  Customers_0.name
FROM sales_Customers AS Customers_0;
```

No `email` column. The data is stored once, in `sales_Customers`. Both services read the same table through their own view.

**Two more things about exposure:**

- Only what's inside a `service { }` gets an address. `sales.Currencies` is in `CustomerService` but not in `ReportService`, so `{{report}}/Currencies` gives 404. That's how you decide what each user can reach.
- CAP builds the address from the service name: `ReportService` becomes `/odata/v4/report`. To choose your own, put `@path: 'manager'` above `service ReportService`. The service then lives at `/odata/v4/manager`. We keep the default today.

Send `GET {{report}}/` now: the service document of the new service lists Customers, Orders and OrderItems. Nothing else.


---

Next: [Part 3](class-03-part-3-learner.md): Choose columns, and a view with totals (Concepts 3 and 4).
