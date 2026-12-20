# Class 2, Part A: Build the simple model (learner version)

Follow these steps on your own laptop. By the end, you'll have a new CAP project with customers, orders and order items, sample data, and a `test.http` file that reads, creates, changes and deletes orders.

You need no SAP or coding background. Every new word gets a one-line explanation.

**Class 2 has two sessions.** Class 2a: how tables link (Excel), then this sample project, then Part B Concepts 2 to 5. Class 2b: Part B Concepts 6 to 11, then Part C: the final project, recap and homework.

**What you'll do**

| Step | What you build |
| --- | --- |
| 1 | An empty CAP project, running |
| 2 | `db/schema.cds` with Customers, Orders and OrderItems |
| 3 | `srv/customer-service.cds`, the API for all three |
| 4 | Sample data in three CSV files |
| 5 | Read the data in the browser |
| 6 | `test.http` with six requests |

Copy each code block exactly. After each step, check the **Expected result** before you go on. If it doesn't match, look at **Common errors** under that step.

## Before you start

You need the same setup as Class 1: Node.js, the CAP tools (`cds -v` works), and VS Code with **SAP CDS Language Support** and **REST Client**. See the laptop setup guide from Class 1.

Windows and Mac use the same commands in this guide. On Windows, if PowerShell says "running scripts is disabled", pick **Command Prompt** or **Git Bash** in the terminal dropdown.

**One thing to know first:** `cds watch` keeps the data in memory. Every time you save a file, CAP restarts and reloads the CSV data. So after every fix, you start again from clean sample data. That's useful today: every proof starts fresh.

---

# Part A: Build the simple model

We rebuild the Class 1 model in a new project, and add order items. It looks fine. In class, we'll find out what's wrong with it, one problem at a time.

## Step 1: Create the project

**Goal:** an empty CAP project, running.

In VS Code, open your course folder (for example `Documents/cap`) with **File → Open Folder**. Open a terminal: **Terminal → New Terminal**. Then type:

```bash
cds init sales-order-items --nodejs
cd sales-order-items
code -r .
```

`code -r .` reopens VS Code on the new folder. If `code` isn't found, use **File → Open Folder** and pick `sales-order-items`.

Open a new terminal in the project, then install and start:

```bash
npm install
cds watch
```

**Expected result:** the terminal shows `No models found in db/,srv/,app/,app/*.` That's fine, the project is empty. Keep `cds watch` running.

**Common errors**

| You see | Fix |
| --- | --- |
| `cds` is not recognized (Windows) | Close VS Code fully and open it again. Still failing: see the laptop setup guide |
| `Port 4004 is already in use` | Your Class 1 app is still running. Press Ctrl+C in that terminal, or close it |
| You created the project inside the Class 1 project | Delete the folder and start again from your course folder |

## Step 2: Describe the data (first version)

**Goal:** Customers, Orders and OrderItems, with no rules at all.

In the `db` folder, create `schema.cds`:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';

// A company that buys from us
entity Customers : cuid, managed {
  name    : String(100);
  email   : String(100);
  city    : String(50);
  country : String(50);
  orders  : Association to many Orders on orders.customer = $self;
}

// The order header: who, when, how much
entity Orders : cuid, managed {
  orderNo   : String(20);
  orderDate : Date;
  amount    : Decimal(10, 2);
  currency  : String(3);
  status    : String(20);
  customer  : Association to Customers;
  items     : Association to many OrderItems on items.order = $self;
}

// One line of an order: one product, how many, at what price
entity OrderItems : cuid {
  position  : Integer;
  product   : String(100);
  quantity  : Integer;
  unitPrice : Decimal(10, 2);
  netAmount : Decimal(10, 2);
  order     : Association to Orders;
}
```

Quick recap of the Class 1 words:

- **Namespace** `sales` is a prefix for all names. `Customers` is really `sales.Customers`.
- An **entity** is one kind of business object. It becomes a table.
- `cuid` adds a unique key called `ID`. `managed` adds createdAt, createdBy, modifiedAt and modifiedBy.
- An **association** links one entity to another. `customer : Association to Customers` adds a column `customer_ID`.

New today:

- **OrderItems** is one line of an order: one product, how many, at what price. One order (the **header**) has many items (the **lines**).
- `order : Association to Orders` on each item points to its order. CAP adds a column `order_ID`.
- `items : Association to many OrderItems on items.order = $self` on Orders is the other direction. `$self` means "this order". It adds no column.
- `unitPrice` and `netAmount` are money, so they use `Decimal(10, 2)`, like `amount` in Orders.

**Expected result:** `cds watch` restarts. It says there are no services yet.

## Step 3: Add the service

**Goal:** an API for all three entities.

In the `srv` folder, create `customer-service.cds`:

```cds
using sales from '../db/schema';

service CustomerService {
  entity Customers  as projection on sales.Customers;
  entity Orders     as projection on sales.Orders;
  entity OrderItems as projection on sales.OrderItems;
}
```

**Expected result:** the terminal shows `serving CustomerService { at: [ '/odata/v4/customer' ] }` and `server listening on { url: 'http://localhost:4004' }`.

### Behind the scenes: what CAP built from your CDS

We wrote about 30 lines of CDS. We never wrote a database table. So who made them? CAP did. Let's look.

**SQL** is the language databases understand. `cds compile` translates our CDS into SQL, without running anything. In the second terminal, type:

```bash
cds compile db --to sql
```

**Expected result** (cds 10.2):

```sql
CREATE TABLE sales_Customers (
  ID NVARCHAR(36) NOT NULL,
  createdAt TIMESTAMP_TEXT,
  createdBy NVARCHAR(255),
  modifiedAt TIMESTAMP_TEXT,
  modifiedBy NVARCHAR(255),
  name NVARCHAR(100),
  email NVARCHAR(100),
  city NVARCHAR(50),
  country NVARCHAR(50),
  PRIMARY KEY(ID)
);

CREATE TABLE sales_Orders (
  ID NVARCHAR(36) NOT NULL,
  createdAt TIMESTAMP_TEXT,
  createdBy NVARCHAR(255),
  modifiedAt TIMESTAMP_TEXT,
  modifiedBy NVARCHAR(255),
  orderNo NVARCHAR(20),
  orderDate DATE_TEXT,
  amount REAL_DECIMAL(10, 2),
  currency NVARCHAR(3),
  status NVARCHAR(20),
  customer_ID NVARCHAR(36),
  PRIMARY KEY(ID)
);

CREATE TABLE sales_OrderItems (
  ID NVARCHAR(36) NOT NULL,
  position INTEGER,
  product NVARCHAR(100),
  quantity INTEGER,
  unitPrice REAL_DECIMAL(10, 2),
  netAmount REAL_DECIMAL(10, 2),
  order_ID NVARCHAR(36),
  PRIMARY KEY(ID)
);
```

Read it line by line, and match it to `schema.cds`:

| In CDS | What CAP made in the database |
| --- | --- |
| `namespace sales;` + `entity Customers` | A table called `sales_Customers`. The dot becomes an underscore |
| `cuid` | A column `ID NVARCHAR(36) NOT NULL`, and `PRIMARY KEY(ID)`. A **primary key** is the column that identifies each row |
| `managed` | Four columns: `createdAt`, `createdBy`, `modifiedAt`, `modifiedBy` |
| `String(100)` | `NVARCHAR(100)`: text, up to 100 characters |
| `customer : Association to Customers` | A column `customer_ID`. This is the **foreign key**: it holds the `ID` of a customer |
| `orders : Association to many Orders on ...` | **Nothing.** No column. CAP finds the orders with the `on` condition when you ask |
| `order : Association to Orders` (in OrderItems) | A column `order_ID` in `sales_OrderItems` |
| `items : Association to many OrderItems on ...` | **Nothing.** `sales_Orders` has no `items` column |

Notice one more thing: there's no `FOREIGN KEY` rule in this SQL. The database itself would accept any value in `customer_ID`. CAP checks links in its own code instead, when we ask it to. We'll see that later in class.

Now look at the service side:

```bash
cds compile srv --to sql
```

At the end you'll find `CREATE VIEW CustomerService_Customers AS SELECT ... FROM sales_Customers`. A **view** is a saved query that looks like a table. Each `projection` in the service becomes a view on top of a table. That's why a projection could hide fields: the view simply doesn't select them.

**Where does this SQL run?** Every time `cds watch` starts, CAP creates these tables in an in-memory SQLite database, then loads the CSV files into them. On SAP HANA Cloud later, the same CDS gives slightly different SQL, for example `DECIMAL` instead of `REAL_DECIMAL`. You don't change your model.

## Step 4: Add sample data

**Goal:** 5 customers, 10 orders and 20 order items.

Open a second terminal (click **+** in the terminal panel), so `cds watch` keeps running, and type:

```bash
cds add data
```

This creates `db/data/sales-Customers.csv`, `db/data/sales-Orders.csv` and `db/data/sales-OrderItems.csv`, each with only a header line. Replace their content.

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
ID,orderNo,orderDate,amount,currency,status,customer_ID,createdAt,createdBy,modifiedAt,modifiedBy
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
```

Each `customer_ID` in the orders file is the `ID` of a customer. That's how each order is linked to its customer.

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
```

Each `order_ID` is the `ID` of an order. Every order gets two items, and they add up to its `amount`. For ORD-2026-001: 5 × 150.00 + 10 × 50.00 = 1250.00. There's no `netAmount` column in the file. We'll come back to that in class.

**Expected result:** the terminal shows `> init from db/data/sales-Customers.csv`, `> init from db/data/sales-Orders.csv` and `> init from db/data/sales-OrderItems.csv`.

**Common errors**

| You see | Fix |
| --- | --- |
| A file has no `init from` line | Its name is wrong. It must be `sales-Customers.csv`, `sales-Orders.csv` or `sales-OrderItems.csv`, in `db/data` |
| `table sales_OrderItems has no column named order` | The CSV header says `order` instead of `order_ID` |

## Step 5: Read data in the browser

**Goal:** check the data, and find the limit of the browser.

Open `http://localhost:4004` (Ctrl+click in the terminal, Cmd+click on Mac) and add these paths after the address:

```text
/odata/v4/customer/Customers
/odata/v4/customer/Orders
/odata/v4/customer/Customers(c0000000-0000-4000-8000-000000000001)?$expand=orders
/odata/v4/customer/Orders?$expand=items
```

**Expected result:** 5 customers, 10 orders, then Acme Corp with its 2 orders, then all 10 orders with 2 items inside each. One header, many lines.

Now try to **create** an order in the browser. You can't. The address bar only sends **GET** requests, which read data. To create, change or delete data, we need other kinds of requests.

## Step 6: What is test.http, and how to write requests

### The concept

- An **HTTP request** is a message to a server: "give me this" or "save this".
- The **method** says what you want: **GET** reads, **POST** creates, **PATCH** changes, **DELETE** removes.
- **test.http** is a plain text file full of requests. The **REST Client** extension in VS Code adds a **Send Request** link above each one, and shows the answer on the right.
- The **response** is the server's answer. It starts with a **status code**, a number that says what happened.

### How one request is built

```http
### 2. Create a new order                     <- a title. ### also separates requests
POST {{service}}/Orders                       <- method, then the address
Content-Type: application/json                <- a header: "my body is JSON"
                                              <- an EMPTY line: headers end here
{                                             <- the body: the data to send
  "orderNo": "ORD-2026-011",
  "customer_ID": "c0000000-0000-4000-8000-000000000002"
}
```

The arrows and notes are only for this explanation. Don't type them.

The rules:

1. Every request starts with `###`. Without it, two requests run into each other.
2. The first line is the method and the address.
3. Headers come right under it, one per line.
4. An **empty line**, then the body. GET and DELETE have no body.
5. The body is **JSON**: names in double quotes, a comma between fields, no comma after the last one.
6. `@server = ...` at the top makes a **variable**. `{{server}}` is replaced by its value, so you type the address once.

### The five requests you'll use all day

In the project folder (next to `package.json`), create `test.http`:

```http
@server = http://localhost:4004
@service = {{server}}/odata/v4/customer

### A1. Read all orders
GET {{service}}/Orders

### A2. Read one order by its key
GET {{service}}/Orders(a0000000-0000-4000-8000-000000000001)

### A3. Read with a query: shipped orders, biggest first, with the customer name
GET {{service}}/Orders?$filter=status eq 'Shipped'&$orderby=amount desc&$expand=customer($select=name)

### A4. Create an order
POST {{service}}/Orders
Content-Type: application/json

{
  "orderNo": "ORD-2026-011",
  "orderDate": "2026-11-01",
  "amount": 450.00,
  "currency": "EUR",
  "status": "New",
  "customer_ID": "c0000000-0000-4000-8000-000000000002"
}

### A5. Change one field of an order
PATCH {{service}}/Orders(a0000000-0000-4000-8000-000000000001)
Content-Type: application/json

{
  "status": "Confirmed"
}

### A6. Delete an order
DELETE {{service}}/Orders(a0000000-0000-4000-8000-000000000010)
```

Click **Send Request** above each one. No link? Install the REST Client extension and reopen the file.

**Expected results**

| Request | Status | What you see |
| --- | --- | --- |
| A1 | 200 OK | 10 orders |
| A2 | 200 OK | ORD-2026-001 only |
| A3 | 200 OK | 4 shipped orders, the biggest first, each with its customer's name |
| A4 | 201 Created | The new order, with an `ID` and the four `managed` fields filled in by CAP |
| A5 | 200 OK | ORD-2026-001 with `"status": "Confirmed"`. Only the fields you send change |
| A6 | 204 No Content | An empty answer. The order is gone |

### Requests that follow the links (associations)

Our three entities are linked: an order points to its customer, and each item points to its order. `$expand` follows a link and puts the linked records inside the answer. Add these at the end of `test.http`:

```http
### L1. Managed to-one, and to-many: an order with its customer and its items
GET {{service}}/Orders(a0000000-0000-4000-8000-000000000001)?$select=orderNo&$expand=customer($select=name),items($select=product,quantity)

### L2. Unmanaged to-many: a customer with all its orders
GET {{service}}/Customers(c0000000-0000-4000-8000-000000000001)?$select=name&$expand=orders($select=orderNo)

### L3. Two links in a row: an item, its order, and that order's customer
GET {{service}}/OrderItems(d0000000-0000-4000-8000-000000000003)?$select=product&$expand=order($select=orderNo;$expand=customer($select=name))

### L4. The foreign key column itself: the items of order 001
GET {{service}}/OrderItems?$filter=order_ID eq a0000000-0000-4000-8000-000000000001&$select=product
```

**Expected results** (tested with cds 10.2)

| Request | Status | What you see | How CAP found it |
| --- | --- | --- | --- |
| L1 | 200 OK | ORD-2026-001, Acme Corp, then Wireless Keyboard (5) and Ergonomic Mouse (10) | `customer`: reads `customer_ID` in the order, finds that customer. `items`: searches OrderItems where `order_ID` is this order |
| L2 | 200 OK | Acme Corp with ORD-2026-001 and ORD-2026-003 | Searches Orders where `customer_ID` is Acme's ID. That's the `on orders.customer = $self` condition |
| L3 | 200 OK | Office Chair, ORD-2026-002, Global Logistics | Follows `order_ID`, then `customer_ID`. A `;` separates options inside brackets |
| L4 | 200 OK | Wireless Keyboard and Ergonomic Mouse | No link followed. It filters on the `order_ID` column directly |

`$select` keeps the answers short: only the fields you name, plus the key.

### Status codes you'll see today

| Code | Name | Meaning |
| --- | --- | --- |
| 200 | OK | Read or changed, here is the data |
| 201 | Created | A new record was saved |
| 204 | No Content | Done, nothing to show (after a delete) |
| 400 | Bad Request | CAP refused your data. Read the `message` |
| 404 | Not Found | Wrong address, or no record with that key |
| 405 | Method Not Allowed | You can't do that on this address |
| 415 | Unsupported Media Type | The `Content-Type` header is missing |
| 500 | Server Error | Something broke. Read the terminal |

**Your turn (5 minutes):** write your own request A7 that creates an order for Starlight Retail (`c0000000-0000-4000-8000-000000000003`), then A8 that changes its amount with PATCH. Use its `ID` from the A7 answer.

**Common errors**

| You see | Fix |
| --- | --- |
| No **Send Request** link | Install REST Client. Every request needs `###` above it |
| `415 Unsupported Media Type` | `Content-Type: application/json` is missing |
| `400` with "Unexpected token" or "JSON" in the message | A JSON mistake: a missing comma, a comma after the last field, or single quotes instead of double quotes |
| The body is ignored | There's no empty line between the headers and the body |
| `404 Not Found` on A2 or A5 | A typo in the key, or the record was deleted. Every save restarts CAP with fresh data, so A6's order comes back |
| `connect ECONNREFUSED` | `cds watch` isn't running |

### Behind the scenes: see the SQL for every request

Every request in `test.http` becomes SQL that CAP sends to the database. We can ask CAP to print it.

Open `package.json` and replace everything with this. The only new part is the `"cds"` block at the end:

```json
{
  "name": "sales-order-items",
  "version": "1.0.0",
  "type": "module",
  "dependencies": {
    "@sap/cds": "^10"
  },
  "devDependencies": {
    "@cap-js/sqlite": "^3"
  },
  "scripts": {
    "start": "cds-serve"
  },
  "private": true,
  "cds": {
    "log": {
      "levels": {
        "sql": "debug"
      }
    }
  }
}
```

Keep your own version numbers if they're different. This works the same on Windows and Mac.

Save, and send request A4 again. **Expected result** in the `cds watch` terminal (long lines cut with `...`):

```text
[odata] - POST /odata/v4/customer/Orders
[sql] - BEGIN
[sql] - INSERT INTO sales_Orders (ID,createdAt,createdBy,modifiedAt,modifiedBy,orderNo,...) SELECT ... session_context('$now') ... session_context('$user.id') ...
[sql] - SELECT ... FROM ...
[sql] - COMMIT
```

What CAP did for us, without a single line of our code:

- **Made a new `ID`** for the order, because of `cuid`.
- **Filled `createdAt` and `modifiedAt`** with the current time (`$now`), and `createdBy` and `modifiedBy` with the user (`$user.id`). We have no login yet, so the user is `anonymous`.
- **Wrapped it in a transaction.** A **transaction** is a group of database steps that succeed or fail together. `BEGIN` starts it, `COMMIT` saves it, `ROLLBACK` cancels it.
- **Read the new order back** with a `SELECT`, to send it in the answer.

Keep this log on for the rest of the class. In each concept, glance at the terminal after you send a request. When you're done, remove the `"cds"` block to make the log quiet again.

---

## Check your work

Your project should now look like this:

```text
sales-order-items/
├── db/
│   ├── schema.cds
│   └── data/
│       ├── sales-Customers.csv
│       ├── sales-Orders.csv
│       └── sales-OrderItems.csv
├── srv/
│   └── customer-service.cds
├── test.http
└── package.json
```

- [ ] `cds watch` runs with no errors
- [ ] The browser shows 5 customers, 10 orders, and 2 items in each order
- [ ] A1 to A6 in `test.http` give 200, 200, 200, 201, 200 and 204
- [ ] L1 to L4 show the linked records
- [ ] Your own A7 and A8 work

**Screenshot for the group:** the answer of request A4 (201 Created), with the new order's `ID` and `createdAt`.

We now have a working app. It reads, creates, changes and deletes. **But is it good?** In class, we'll find out.

Next: Part B, `class-02-part-b-learner.md`.
