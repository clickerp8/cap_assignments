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

## Part B: Add Products

The sales manager looks at an order and asks: "1,250 euros. For what?" Right now an order doesn't say what was sold. We fix that.

### Step 8: Add the Products entity

Open `db/schema.cds`. Add this at the **end** of the file:

```cds
// Something we sell
entity Products : cuid, managed {
  productNo : String(20) @mandatory;
  name      : String(100) @mandatory;
  price     : Decimal(10,2);
  currency  : String(3) default 'EUR';
  stock     : Integer default 0;          // pieces we have in the warehouse
  orders    : Association to many Orders on orders.product = $self;  // all orders of this product
}
```

It's the same pattern as Customers. `Association to many Orders` lets you open a product and see its orders. It adds no column.

### Step 9: Link each order to a product

In `db/schema.cds`, replace the `Orders` entity with this. Two lines are new: `product` and `quantity`.

```cds
// One order placed by a customer
entity Orders : cuid, managed {
  orderNo   : String(20) @mandatory;
  orderDate : Date;
  amount    : Decimal(10,2);
  currency  : String(3) default 'EUR';
  status    : String(20) default 'New';
  customer  : Association to Customers;  // the customer who placed the order
  product   : Association to Products;   // the product on this order (only one, for now)
  quantity  : Integer default 1;          // how many pieces of that product
}
```

`product` adds a hidden field called `product_ID`. You need that name in the CSV file.

### Step 10: Show Products in the service

Replace `srv/customer-service.cds` with:

```cds
using sales from '../db/schema';

service CustomerService {
  entity Customers as projection on sales.Customers;
  entity Orders    as projection on sales.Orders;
  entity Products  as projection on sales.Products;
}
```

Open `http://localhost:4004/odata/v4/customer/Products`. The list is empty: no data yet.

### Step 11: Add product data

Create `db/data/sales-Products.csv`:

```csv
ID,productNo,name,price,currency,stock,createdAt,createdBy,modifiedAt,modifiedBy
b0000000-0000-4000-8000-000000000001,PRD-100,Office Chair,250.00,EUR,40,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b0000000-0000-4000-8000-000000000002,PRD-200,Standing Desk,560.00,EUR,15,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b0000000-0000-4000-8000-000000000003,PRD-300,Monitor 27 inch,320.00,EUR,25,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
b0000000-0000-4000-8000-000000000004,PRD-400,Laptop Stand,45.00,EUR,120,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
```


Product IDs start with `b`, customer IDs with `c`, order IDs with `a`.

### Step 12: Give every order a product

Replace everything in `db/data/sales-Orders.csv`. Two columns are new, `product_ID` and `quantity`, and the amount is now price × quantity.

```csv
ID,orderNo,orderDate,amount,currency,status,customer_ID,product_ID,quantity,createdAt,createdBy,modifiedAt,modifiedBy
a0000000-0000-4000-8000-000000000001,ORD-2026-001,2026-10-01,1250.00,EUR,New,c0000000-0000-4000-8000-000000000001,b0000000-0000-4000-8000-000000000001,5,2026-10-01T09:00:00Z,admin,2026-10-01T09:00:00Z,admin
a0000000-0000-4000-8000-000000000002,ORD-2026-002,2026-10-05,8400.00,EUR,Shipped,c0000000-0000-4000-8000-000000000002,b0000000-0000-4000-8000-000000000002,15,2026-10-05T09:00:00Z,admin,2026-10-05T09:00:00Z,admin
a0000000-0000-4000-8000-000000000003,ORD-2026-003,2026-10-09,560.00,EUR,New,c0000000-0000-4000-8000-000000000001,b0000000-0000-4000-8000-000000000002,1,2026-10-09T09:00:00Z,admin,2026-10-09T09:00:00Z,admin
a0000000-0000-4000-8000-000000000004,ORD-2026-004,2026-10-12,2880.00,EUR,New,c0000000-0000-4000-8000-000000000003,b0000000-0000-4000-8000-000000000003,9,2026-10-12T09:00:00Z,admin,2026-10-12T09:00:00Z,admin
a0000000-0000-4000-8000-000000000005,ORD-2026-005,2026-10-15,3920.00,EUR,Shipped,c0000000-0000-4000-8000-000000000003,b0000000-0000-4000-8000-000000000002,7,2026-10-15T09:00:00Z,admin,2026-10-15T09:00:00Z,admin
a0000000-0000-4000-8000-000000000006,ORD-2026-006,2026-10-18,1750.00,EUR,New,c0000000-0000-4000-8000-000000000004,b0000000-0000-4000-8000-000000000001,7,2026-10-18T09:00:00Z,admin,2026-10-18T09:00:00Z,admin
a0000000-0000-4000-8000-000000000007,ORD-2026-007,2026-10-20,6400.00,EUR,Shipped,c0000000-0000-4000-8000-000000000002,b0000000-0000-4000-8000-000000000003,20,2026-10-20T09:00:00Z,admin,2026-10-20T09:00:00Z,admin
a0000000-0000-4000-8000-000000000008,ORD-2026-008,2026-10-22,720.00,EUR,New,c0000000-0000-4000-8000-000000000005,b0000000-0000-4000-8000-000000000004,16,2026-10-22T09:00:00Z,admin,2026-10-22T09:00:00Z,admin
a0000000-0000-4000-8000-000000000009,ORD-2026-009,2026-10-24,3250.00,EUR,Shipped,c0000000-0000-4000-8000-000000000005,b0000000-0000-4000-8000-000000000001,13,2026-10-24T09:00:00Z,admin,2026-10-24T09:00:00Z,admin
a0000000-0000-4000-8000-000000000010,ORD-2026-010,2026-10-26,990.00,EUR,New,c0000000-0000-4000-8000-000000000004,b0000000-0000-4000-8000-000000000004,22,2026-10-26T09:00:00Z,admin,2026-10-26T09:00:00Z,admin
```


### Step 13: Show products in Fiori

Replace `app/annotations.cds` with this full version. The Orders list now shows the customer, product and quantity, and Products gets its own screen.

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

// Orders: columns, now with customer, product and quantity
annotate service.Orders with @(
  UI.LineItem : [
    { Value : orderNo,       Label : 'Order No' },
    { Value : orderDate,     Label : 'Date' },
    { Value : customer.name, Label : 'Customer' },
    { Value : product.name,  Label : 'Product' },
    { Value : quantity,      Label : 'Quantity' },
    { Value : amount,        Label : 'Amount' },
    { Value : status,        Label : 'Status' },
  ],
);

// Products: columns, filters and page title
annotate service.Products with @(
  UI.HeaderInfo      : {
    TypeName       : 'Product',
    TypeNamePlural : 'Products',
    Title          : { Value : name },
  },
  UI.SelectionFields : [ productNo, name ],
  UI.LineItem        : [
    { Value : productNo, Label : 'Product No' },
    { Value : name,      Label : 'Name' },
    { Value : price,     Label : 'Price' },
    { Value : currency,  Label : 'Currency' },
    { Value : stock,     Label : 'Stock' },
  ],
);
```

`customer.name` and `product.name` follow the association, so you see "Acme Corp" and "Office Chair", not long IDs.

Save. On the welcome page, click **Fiori preview** next to **Products**, then **Go**. You see four products.

## Part C: Test it

Add these requests at the end of your `test.http`:

```http
### ---------- P1: Products ----------

### 9. Read all products
GET {{service}}/Products

### 10. Read orders with the product name and quantity
GET {{service}}/Orders?$select=orderNo,quantity,amount&$expand=product($select=name,price)

### 11. Read a product with all its orders
GET {{service}}/Products(b0000000-0000-4000-8000-000000000002)?$expand=orders($select=orderNo,quantity)

### 12. Create a new product
POST {{service}}/Products
Content-Type: application/json

{
  "productNo": "PRD-500",
  "name": "Desk Lamp",
  "price": 35.00,
  "stock": 60
}

### 13. Create an order for 2 monitors for Starlight Retail
POST {{service}}/Orders
Content-Type: application/json

{
  "orderNo": "ORD-2026-101",
  "orderDate": "2026-11-15",
  "amount": 640.00,
  "quantity": 2,
  "customer_ID": "c0000000-0000-4000-8000-000000000003",
  "product_ID": "b0000000-0000-4000-8000-000000000003"
}

### 14. Create a product without a name: refused with 400 (@mandatory)
POST {{service}}/Products
Content-Type: application/json

{ "productNo": "PRD-600" }
```

| Request | What you should see |
| --- | --- |
| 9 | 200 OK, 4 products |
| 10 | 200 OK, every order with its product name |
| 11 | 200 OK, Standing Desk with 3 orders: ORD-2026-002, 003 and 005 |
| 12 | 201 Created |
| 13 | 201 Created |
| 14 | 400 Bad Request, "Provide the missing value", target `name` |

## Done checklist

- [ ] `/odata/v4/customer/Products` shows 4 products.
- [ ] Every order shows a product with `$expand=product`.
- [ ] The Products Fiori preview shows a list with 5 columns.
- [ ] Requests 9 to 14 give the results in the table.
- [ ] You can explain, in one sentence, what `product_ID` is.
- [ ] You posted your two screenshots in the WhatsApp group.

## Common mistakes

| You see | Why | Fix |
| --- | --- | --- |
| `cds` is not recognized (Windows) | The terminal started before the install | Close VS Code completely and open it again |
| Port 4004 is already in use | Another `cds watch` is running | Press Ctrl+C in that terminal |
| No data, or Products list is empty | CSV named `Products.csv` | Rename it `sales-Products.csv` |
| `$expand=product` returns `null` | Column named `product` or `productID` | The column must be `product_ID` |
| Some orders have no product or customer | An ID in the CSV doesn't match | Copy the IDs from the other CSV file |
| A CSV row is split over two lines | Part of a row was copied | Use the copy button on the CSV block |
| No Send Request link | REST Client isn't installed | Install the REST Client extension |
| 415 error on a POST | `Content-Type` line missing | Add `Content-Type: application/json` |

## Want more? (optional)

1. Add a `category` field to Products (for example Furniture or Electronics) and show it in the list.
2. Add `@mandatory` to `quantity`. What happens if you create an order without one?
3. Give the order page a title, so it shows the order number instead of the ID. (Hint: look at `UI.HeaderInfo`.)

## What's next

Look at your Orders entity. It has **one** `product` field. A real customer orders a chair, a desk and a monitor at the same time, and with our model that's three separate orders.

And your code lives only on your laptop. In class 2, we fix both: **order items** (one order, many lines) and **Git** (save your code on GitHub).
