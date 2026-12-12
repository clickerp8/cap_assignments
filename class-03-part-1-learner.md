# Class 3, Part 1 of 5: A fresh project (Steps 1 to 5)

In Class 2, we built a solid data model: customers, orders, order items, and many rules that keep the data clean.

Today a new person uses our app: the **sales manager**. The manager doesn't want to type data. The manager wants **answers**. *"Which big orders are shipped? What are total sales per customer? Which products sell best?"*

Our service only gives raw rows. Today we fix that, one question at a time.

You can follow it with no SAP or coding background. Every new word gets a one-line explanation.

## How every concept works today

Same four beats as Class 2. Each concept starts with a 30-second look back at its Excel sheet.

| Beat | What happens |
| --- | --- |
| 1. The pain | The manager asks a question, and our app can't answer it well |
| 2. The concept | One new word, explained in one sentence |
| 3. The fix | We change the code, complete file shown |
| 4. The proof | We send the request again, and we get the answer |

## The manager's questions, and the concept that answers each one

| # | The manager asks | Concept that answers it |
| --- | --- | --- |
| 1 | "Show me only the shipped orders over 3,000, biggest first, with just the number, amount and customer." | OData query options: `$filter`, `$select`, `$expand`, `$orderby`, `$top`, `$skip`, `$count`. Plus batch requests |
| 2 | "I want my own app. I must not see customer emails. And I must never change data by mistake." | A second service, `@readonly`, `excluding` |
| 3 | "Why do I have to open the customer to see its name? Put the name right in the order list." | Projection with a column list, renaming with `as`, paths like `customer.name` |
| 4 | "What are the total sales per customer?" | A CDS view with `group by`, `count` and `sum` |
| 5 | "And per month? Which 5 products sell best? And show me VAT and order size per order." | More views: date functions, a path in `where`, a view on a view, `order by` and `limit`, an explicit join, calculated fields |
| 6 | Optional: "Can't the app just ask for totals?" | `$apply`, and when a view is the better choice |

## Before you start

We start a **new project** today, so you don't need your Class 2 or P2 project. Same setup as before: Node.js, the CAP tools (`cds -v` works), and VS Code with **SAP CDS Language Support** and **REST Client**.

Windows and Mac use the same commands in this guide.

**Reminder:** `cds watch` keeps the data in memory. Every time you save a file, CAP restarts and loads the CSV data again.

---

We start from an empty folder, so everyone starts from the same place, whatever happened with Class 2 or P2. The model is the one from Class 2, a little smaller: customers, orders, order items and currencies. Nothing new to learn in Part A. Just build it, check it, and go.

## Step 1: Create the project

**Goal:** an empty CAP project, running.

In VS Code, open your course folder (for example `Documents/cap`) with **File → Open Folder**. Open a terminal (**Terminal → New Terminal**) and type:

```bash
cds init sales-reports --nodejs
cd sales-reports
code -r .
```

`code -r .` reopens VS Code on the new folder. If `code` isn't found, use **File → Open Folder** and pick `sales-reports`.

Open a new terminal in the project, then install and start:

```bash
npm install
cds watch
```

**Expected result:** `No models found in db/,srv/,app/,app/*.` That's fine, the project is empty. Keep `cds watch` running.

**Common errors**

| You see | Fix |
| --- | --- |
| `cds` is not recognized (Windows) | Close VS Code fully and open it again. Still failing: see the laptop setup guide |
| `Port 4004 is already in use` | Another app is still running. Press Ctrl+C in that terminal, or close it |
| You created the project inside another project | Delete the folder and start again from your course folder |

## Step 2: The data model

**Goal:** the same model as Class 2, ready for reports.

In the `db` folder, create `common.cds`:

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

In the `db` folder, create `schema.cds`:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';
using { sales.Amount, sales.OrderStatus, sales.Address } from './common';

// A company that buys from us
entity Customers : cuid, managed, Address {
  name   : String(100) @mandatory;
  email  : String(100);
  // Association: a customer and its orders live on their own
  orders : Association to many Orders on orders.customer = $self;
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
  // Composition: the items are PART of the order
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

// A list of currencies, with a key we choose ourselves
entity Currencies {
  key code : String(3);
  name     : String(50);
}
```

Quick recap of the Class 2 words, one line each:

- **Custom type** `Amount`: a type you name once and reuse.
- **Enum** `OrderStatus`: the only allowed values. `@assert.range` makes CAP refuse anything else.
- **Aspect** `Address`: ready-made fields, here city and country.
- **Association**: a link between two separate things. `customer` adds the column `customer_ID`.
- **Composition**: a link from a whole to its parts. Delete an order, its items go too.
- **Calculated field** `netAmount`: worked out on every read, never stored.
- **Your own key** `code` in Currencies, so the order gets a column `currency_code`.

**Expected result:** `cds watch` restarts. It says there are no services yet.

## Step 3: The service

**Goal:** an API for the sales team, to read and write everything.

In the `srv` folder, create `customer-service.cds`:

```cds
using sales from '../db/schema';

service CustomerService {
  entity Customers    as projection on sales.Customers;
  entity Orders       as projection on sales.Orders;
  entity OrderItems   as projection on sales.OrderItems;
  entity Currencies   as projection on sales.Currencies;
}
```

**Expected result:** the terminal shows `serving CustomerService { at: [ '/odata/v4/customer' ] }`. Open `http://localhost:4004` (Ctrl+click the link in the terminal). You see Customers, Orders, OrderItems and Currencies, all empty.

## Step 4: Sample data

**Goal:** 5 customers, 14 orders, 27 order items, 4 currencies.

Create the folder `db/data`. **Get the four CSV files from the class group** and put them in `db/data`. Typing them takes too long. Or copy them from below.

The file names must be exactly these: `sales-` + entity name + `.csv`.

`db/data/sales-Currencies.csv`:

```csv
code,name
EUR,Euro
USD,US Dollar
INR,Indian Rupee
GBP,British Pound
```

`db/data/sales-Customers.csv`:

```csv
ID,name,email,city,country,createdAt,createdBy,modifiedAt,modifiedBy
c0000000-0000-4000-8000-000000000001,Acme Corp,orders@acme.example,Berlin,Germany,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
c0000000-0000-4000-8000-000000000002,Global Logistics,buy@globallogistics.example,Rotterdam,Netherlands,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
c0000000-0000-4000-8000-000000000003,Starlight Retail,purchase@starlight.example,Hyderabad,India,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
c0000000-0000-4000-8000-000000000004,Nordic Foods,info@nordicfoods.example,Oslo,Norway,2026-10-15T09:00:00Z,admin,2026-10-15T09:00:00Z,admin
c0000000-0000-4000-8000-000000000005,Sunrise Pharma,procurement@sunrisepharma.example,Mumbai,India,2026-10-15T09:00:00Z,admin,2026-10-15T09:00:00Z,admin
```

`db/data/sales-Orders.csv`:

```csv
ID,orderNo,orderDate,amount,currency_code,status,customer_ID,createdAt,createdBy,modifiedAt,modifiedBy
a0000000-0000-4000-8000-000000000001,ORD-2026-001,2026-10-01,1250.00,EUR,New,c0000000-0000-4000-8000-000000000001,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
a0000000-0000-4000-8000-000000000002,ORD-2026-002,2026-10-05,8400.50,EUR,Shipped,c0000000-0000-4000-8000-000000000002,2026-10-05T09:00:00Z,admin,2026-10-05T09:00:00Z,admin
a0000000-0000-4000-8000-000000000003,ORD-2026-003,2026-10-09,560.00,EUR,New,c0000000-0000-4000-8000-000000000001,2026-10-09T09:00:00Z,admin,2026-10-09T09:00:00Z,admin
a0000000-0000-4000-8000-000000000004,ORD-2026-004,2026-10-12,2975.00,EUR,New,c0000000-0000-4000-8000-000000000003,2026-10-12T09:00:00Z,admin,2026-10-12T09:00:00Z,admin
a0000000-0000-4000-8000-000000000005,ORD-2026-005,2026-10-15,4100.00,EUR,Shipped,c0000000-0000-4000-8000-000000000003,2026-10-15T09:00:00Z,admin,2026-10-15T09:00:00Z,admin
a0000000-0000-4000-8000-000000000006,ORD-2026-006,2026-10-18,1890.00,EUR,New,c0000000-0000-4000-8000-000000000004,2026-10-18T09:00:00Z,admin,2026-10-18T09:00:00Z,admin
a0000000-0000-4000-8000-000000000007,ORD-2026-007,2026-10-20,6320.00,EUR,Shipped,c0000000-0000-4000-8000-000000000002,2026-10-20T09:00:00Z,admin,2026-10-20T09:00:00Z,admin
a0000000-0000-4000-8000-000000000008,ORD-2026-008,2026-10-22,745.50,EUR,New,c0000000-0000-4000-8000-000000000005,2026-10-22T09:00:00Z,admin,2026-10-22T09:00:00Z,admin
a0000000-0000-4000-8000-000000000009,ORD-2026-009,2026-10-24,3260.00,EUR,Shipped,c0000000-0000-4000-8000-000000000005,2026-10-24T09:00:00Z,admin,2026-10-24T09:00:00Z,admin
a0000000-0000-4000-8000-000000000010,ORD-2026-010,2026-10-26,980.00,EUR,New,c0000000-0000-4000-8000-000000000004,2026-10-26T09:00:00Z,admin,2026-10-26T09:00:00Z,admin
a0000000-0000-4000-8000-000000000011,ORD-2026-011,2026-11-03,2000.00,EUR,New,c0000000-0000-4000-8000-000000000001,2026-11-03T09:00:00Z,admin,2026-11-03T09:00:00Z,admin
a0000000-0000-4000-8000-000000000012,ORD-2026-012,2026-11-10,2380.00,EUR,Shipped,c0000000-0000-4000-8000-000000000003,2026-11-10T09:00:00Z,admin,2026-11-10T09:00:00Z,admin
a0000000-0000-4000-8000-000000000013,ORD-2026-013,2026-11-14,12800.00,EUR,Cancelled,c0000000-0000-4000-8000-000000000002,2026-11-14T09:00:00Z,admin,2026-11-14T09:00:00Z,admin
a0000000-0000-4000-8000-000000000014,ORD-2026-014,2026-12-02,3030.00,EUR,Confirmed,c0000000-0000-4000-8000-000000000005,2026-12-02T09:00:00Z,admin,2026-12-02T09:00:00Z,admin
```

`db/data/sales-OrderItems.csv`:

```csv
ID,position,product,quantity,unitPrice,order_ID
d0000000-0000-4000-8000-000000000001,1,Wireless Keyboard,5,150.00,a0000000-0000-4000-8000-000000000001
d0000000-0000-4000-8000-000000000002,2,Ergonomic Mouse,10,50.00,a0000000-0000-4000-8000-000000000001
d0000000-0000-4000-8000-000000000003,1,Office Chair,10,640.00,a0000000-0000-4000-8000-000000000002
d0000000-0000-4000-8000-000000000004,2,Desk Mat,10,200.05,a0000000-0000-4000-8000-000000000002
d0000000-0000-4000-8000-000000000005,1,USB-C Hub,8,45.00,a0000000-0000-4000-8000-000000000003
d0000000-0000-4000-8000-000000000006,2,HDMI Cable 2m,10,20.00,a0000000-0000-4000-8000-000000000003
d0000000-0000-4000-8000-000000000007,1,Monitor 27in,5,495.00,a0000000-0000-4000-8000-000000000004
d0000000-0000-4000-8000-000000000008,2,Monitor Arm,5,100.00,a0000000-0000-4000-8000-000000000004
d0000000-0000-4000-8000-000000000009,1,Laptop Stand,20,80.00,a0000000-0000-4000-8000-000000000005
d0000000-0000-4000-8000-000000000010,2,Docking Station,10,250.00,a0000000-0000-4000-8000-000000000005
d0000000-0000-4000-8000-000000000011,1,Webcam HD,12,95.00,a0000000-0000-4000-8000-000000000006
d0000000-0000-4000-8000-000000000012,2,Headset,10,75.00,a0000000-0000-4000-8000-000000000006
d0000000-0000-4000-8000-000000000013,1,Laptop 14in,4,1450.00,a0000000-0000-4000-8000-000000000007
d0000000-0000-4000-8000-000000000014,2,Laptop Bag,8,65.00,a0000000-0000-4000-8000-000000000007
d0000000-0000-4000-8000-000000000015,1,Printer Paper Box,15,29.70,a0000000-0000-4000-8000-000000000008
d0000000-0000-4000-8000-000000000016,2,Toner Cartridge,4,75.00,a0000000-0000-4000-8000-000000000008
d0000000-0000-4000-8000-000000000017,1,Barcode Scanner,6,360.00,a0000000-0000-4000-8000-000000000009
d0000000-0000-4000-8000-000000000018,2,Label Printer,2,550.00,a0000000-0000-4000-8000-000000000009
d0000000-0000-4000-8000-000000000019,1,Desk Lamp,14,45.00,a0000000-0000-4000-8000-000000000010
d0000000-0000-4000-8000-000000000020,2,Cable Organizer,25,14.00,a0000000-0000-4000-8000-000000000010
d0000000-0000-4000-8000-000000000021,1,Wireless Keyboard,10,150.00,a0000000-0000-4000-8000-000000000011
d0000000-0000-4000-8000-000000000022,2,Ergonomic Mouse,10,50.00,a0000000-0000-4000-8000-000000000011
d0000000-0000-4000-8000-000000000023,1,Monitor 27in,4,495.00,a0000000-0000-4000-8000-000000000012
d0000000-0000-4000-8000-000000000024,2,Monitor Arm,4,100.00,a0000000-0000-4000-8000-000000000012
d0000000-0000-4000-8000-000000000025,1,Office Chair,20,640.00,a0000000-0000-4000-8000-000000000013
d0000000-0000-4000-8000-000000000026,1,Laptop 14in,2,1450.00,a0000000-0000-4000-8000-000000000014
d0000000-0000-4000-8000-000000000027,2,Laptop Bag,2,65.00,a0000000-0000-4000-8000-000000000014
```

What's in the data:

- Orders **ORD-2026-001** to **010** are from October. **011** and **012** are from November. **014** is from December.
- **ORD-2026-013** is a big order from Global Logistics, 12,800 euros, and it is **Cancelled**. Remember this order. It will try to fool our report in Concept 4.
- Each order amount is exactly the sum of its items. For example, ORD-2026-011: 10 × 150 + 10 × 50 = 2,000.

**Expected result:** the terminal shows four `> init from db/data/...` lines. In the browser, `Orders` has 14 orders.

**Common errors**

| You see | Fix |
| --- | --- |
| A file has no `init from` line | Its name is wrong, or it isn't in `db/data` |
| `table sales_Orders has no column named currency` | The header in the orders file must say `currency_code` |
| `UNIQUE constraint failed` | A row is in the file twice. Copy the file again |
| An error on the last line | Delete the empty last line |

## Step 5: A http file for today

**Goal:** a file with today's requests.

In the project root (next to `package.json`), create `test-report.http`:

```http
@server = http://localhost:4004
@customer = {{server}}/odata/v4/customer
@report = {{server}}/odata/v4/report

### 0. All orders, the way we read them so far
GET {{customer}}/Orders
```

Click **Send Request** above request 0.

**Expected result:** `200 OK` and 14 orders, each with 11 fields: ID, createdAt, createdBy, and so on.

`@report` points to a service that doesn't exist yet. We create it in Concept 2.

---

Next: [Part 2](class-03-part-2-learner.md): OData fundamentals, query options and a second service (Step 6, Concepts 1 and 2).
