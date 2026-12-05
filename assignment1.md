# Project P1: Customer Sales

**SAP BTP CAP · Class 1 assignment** · About 90 minutes · VS Code · localhost:4004 · no JavaScript

Build the class app on your laptop, then add Products, so every order says what was sold.


## What you will have at the end

- The Customers and Orders app from class, built by you, on your own laptop.
- A new **Products** entity with four products.
- Every order linked to one product, with a quantity.
- Fiori screens for Customers, Orders and Products.
- Six new requests in `test.http` that prove it all works.

**Send your result:** when you finish, post two screenshots in the class WhatsApp group: the Products Fiori list, and request 13 in `test.http` showing **201 Created**.

## Words you will meet

| Word | Meaning in one sentence |
| --- | --- |
| **CAP** | SAP's framework for business apps: you describe the data, CAP builds the rest. |
| **CDS** | The simple language CAP uses to describe data, in `.cds` files. |
| **Entity** | One kind of business object, like Customers. It becomes a database table. |
| **Aspect** | A ready-made set of fields you add with one word, like `cuid` or `managed`. |
| **Association** | A link from one entity to another, like an order to its customer. |
| **Service** | The front door of your app. It decides which entities others can use. |
| **OData** | The standard web language SAP apps use to send data. |
| **CSV file** | A text file with rows of data, like a simple Excel sheet. |
| **Annotation** | A note in CDS, starting with `@`, that tells Fiori how to show data. |

## Before you start

You need four free things on your laptop. If you did the laptop setup before class, you already have them.

1. **Node.js 24 LTS** from nodejs.org.
2. **The CAP tools.** In a terminal, run `npm i -g @sap/cds-dk`, then `cds -v` to check.
3. **VS Code** from code.visualstudio.com.
4. **Two VS Code extensions:** SAP CDS Language Support, and REST Client.

> **CSV data:** copy each CSV block with the copy button at its top right, so every row stays on one line.

## Part A: Build the class app

### Step 1: Create the project

Make a folder for your course work, for example `Documents/cap`, and open it in VS Code with **File → Open Folder**. Then open a terminal: **Terminal → New Terminal**.

```bash
cds init cap-first-app-sales-orders --nodejs
cd cap-first-app-sales-orders
code -r .
```

`code -r .` opens the new project in VS Code. If it isn't found, use **File → Open Folder** and pick `cap-first-app-sales-orders`. Open a new terminal there, then:

```bash
npm install
cds watch
```

CAP made three folders: `db` (what we store), `srv` (what we show) and `app` (how it looks). `cds watch` runs the app and restarts it every time you save. It says "no models found" for now. Keep it running.

### Step 2: Describe the data

Create `db/schema.cds`:

```cds
namespace sales;

using { cuid, managed } from '@sap/cds/common';

// A company that buys from us
entity Customers : cuid, managed {
  name    : String(100) @mandatory;
  email   : String(100);
  city    : String(50);
  country : String(50);
  orders  : Association to many Orders on orders.customer = $self;  // all orders of this customer
}

// One order placed by a customer
entity Orders : cuid, managed {
  orderNo   : String(20) @mandatory;
  orderDate : Date;
  amount    : Decimal(10,2);
  currency  : String(3) default 'EUR';
  status    : String(20) default 'New';
  customer  : Association to Customers;  // the customer who placed the order
}
```

- `cuid` adds a unique key called `ID`. `managed` adds createdAt, createdBy, modifiedAt and modifiedBy.
- `@mandatory` means the field can't be empty.
- `customer : Association to Customers` adds a hidden column called `customer_ID`.

### Step 3: Add the service

Create `srv/customer-service.cds`:

```cds
using sales from '../db/schema';

service CustomerService {
  entity Customers as projection on sales.Customers;
  entity Orders    as projection on sales.Orders;
}
```

Save. Your API now runs at `http://localhost:4004/odata/v4/customer`.

### Step 4: Add sample data

Open a second terminal (the **+** in the terminal panel) and run:

```bash
cds add data
```

CAP creates `db/data/sales-Customers.csv` and `db/data/sales-Orders.csv`. The name is always namespace, dash, entity name. Replace the content of each file.

**db/data/sales-Customers.csv**

```csv
ID,name,email,city,country,createdAt,createdBy,modifiedAt,modifiedBy
c0000000-0000-4000-8000-000000000001,Acme Corp,orders@acme.example,Berlin,Germany,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
c0000000-0000-4000-8000-000000000002,Global Logistics,buy@globallogistics.example,Rotterdam,Netherlands,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
c0000000-0000-4000-8000-000000000003,Starlight Retail,purchase@starlight.example,Hyderabad,India,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
c0000000-0000-4000-8000-000000000004,Nordic Foods,info@nordicfoods.example,Oslo,Norway,2026-10-15T09:00:00Z,admin,2026-10-15T09:00:00Z,admin
c0000000-0000-4000-8000-000000000005,Sunrise Pharma,procurement@sunrisepharma.example,Mumbai,India,2026-10-15T09:00:00Z,admin,2026-10-15T09:00:00Z,admin
```


**db/data/sales-Orders.csv**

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


Each `customer_ID` in the orders file is the `ID` of a customer. That is how every order is linked to its customer.

### Step 5: Read the data in the browser

Ctrl+click `http://localhost:4004` in the terminal (Cmd+click on Mac). Then try these addresses:

```text
http://localhost:4004/odata/v4/customer/Customers
http://localhost:4004/odata/v4/customer/Orders
http://localhost:4004/odata/v4/customer/Customers(c0000000-0000-4000-8000-000000000001)?$expand=orders
http://localhost:4004/odata/v4/customer/Orders?$filter=status eq 'New'&$orderby=amount desc
```

### Step 6: Create data with test.http

Create `test.http` in the project folder (next to `package.json`):

```http
@server = http://localhost:4004
@service = {{server}}/odata/v4/customer

### 1. Read all customers
GET {{service}}/Customers

### 2. Create a new order for Global Logistics
POST {{service}}/Orders
Content-Type: application/json

{
  "orderNo": "ORD-2026-100",
  "orderDate": "2026-10-26",
  "amount": 3200.00,
  "customer_ID": "c0000000-0000-4000-8000-000000000002"
}

### 3. Create a customer without a name: refused with 400 (@mandatory)
POST {{service}}/Customers
Content-Type: application/json

{ "city": "Paris" }
```

Click **Send Request** above each one. You should get **200 OK**, **201 Created**, and **400 Bad Request**.

### Step 7: Show it in Fiori

Create `app/annotations.cds`:

```cds
using CustomerService as service from '../srv/customer-service';

// Customers: list columns, filters and page title
annotate service.Customers with @(
  UI.HeaderInfo      : {
    TypeName       : 'Customer',
    TypeNamePlural : 'Customers',
    Title          : { Value : name },
  },
  UI.SelectionFields : [ city, country ],
  UI.LineItem        : [
    { Value : name,    Label : 'Name' },
    { Value : email,   Label : 'Email' },
    { Value : city,    Label : 'City' },
    { Value : country, Label : 'Country' },
  ],
  UI.Facets          : [
    { $Type : 'UI.ReferenceFacet', Label : 'Orders', Target : 'orders/@UI.LineItem' },
  ],
);

// Orders: columns for the orders table on the customer page
annotate service.Orders with @(
  UI.LineItem : [
    { Value : orderNo,   Label : 'Order No' },
    { Value : orderDate, Label : 'Date' },
    { Value : amount,    Label : 'Amount' },
    { Value : currency,  Label : 'Currency' },
    { Value : status,    Label : 'Status' },
  ],
);
```

Save. On the `localhost:4004` welcome page, click **Fiori preview** next to **Customers**, then press **Go**. Click Acme Corp: the page title shows its name, and you see its orders.

**Part A check:** 5 customers, 10 orders, `$expand=orders` works, and the Fiori list shows customers.

