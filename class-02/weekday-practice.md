# Class 2: Weekday practice guide (Monday to Friday)

You asked for more step-by-step practice during the week. Here it is: one small project, built a little more each day. About 45 minutes a day.

The project is a **library**: publishers, books, chapters and authors. It's new, so you can't copy from class. But every step uses something from Class 2, and each day says which part.

**How to use it**

- Do one day at a time, in order. Each day starts from the project as you left it the day before.
- Type the code yourself instead of copying, at least the first time. Typing is how it sticks.
- Every day ends with **Check yourself** questions. Answers are at the end of the file.
- Post the day's screenshot in the WhatsApp group. Stuck? Post the error message and the day and step number.

| Day | What you build | Class 2 topic you practise |
| --- | --- | --- |
| Monday | Publishers and Books, sample data, test.http | Part A, Excel sheets 2 and 3 |
| Tuesday | Rules: mandatory, default, custom type, enum, aspect | Concepts 2 to 5 |
| Wednesday | Chapters inside a book: composition and a calculated field | Concepts 6 and 7, Excel sheet 6 |
| Thursday | Authors: many-to-many, and the SQL behind it | Concept 8, Excel sheet 5 |
| Friday | Data checks, your own key, filters through links | Concepts 9 to 11, Excel sheet 8 |

Thursday and Friday use topics from Class 2b. If you haven't done them in class yet, read the concept in Part B first. Doing them this week is the best preparation for 2b.

---

## Monday: Publishers and Books (about 45 minutes)

**Goal:** a new project with two linked entities. **Practise:** Part A, Excel sheets 2 and 3.

### Step 1: Create the project

Open your course folder in VS Code (not the Class 2 project). In a terminal:

```bash
cds init library --nodejs
cd library
code -r .
```

In the new window, open a terminal and run:

```bash
npm install
cds watch
```

**Expected:** `No models found`. Keep `cds watch` running.

### Step 2: The data model

Create `db/schema.cds`:

```cds
namespace library;

using { cuid, managed } from '@sap/cds/common';

// A company that prints books
entity Publishers : cuid, managed {
  name    : String(100);
  city    : String(50);
  country : String(50);
  books   : Association to many Books on books.publisher = $self;
}

// One book title in our library
entity Books : cuid, managed {
  title     : String(150);
  isbn      : String(20);
  price     : Decimal(10, 2);
  stock     : Integer;
  status    : String(20);
  publisher : Association to Publishers;
}
```

Before you save, answer for yourself: **which table will get a new column, and what will it be called?** (Think of Excel sheet 2.) Then check in Step 4.

### Step 3: The service

Create `srv/library-service.cds`:

```cds
using library from '../db/schema';

service LibraryService {
  entity Publishers as projection on library.Publishers;
  entity Books      as projection on library.Books;
}
```

**Expected:** `serving LibraryService { at: [ '/odata/v4/library' ] }`.

### Step 4: Look at the SQL

In a second terminal:

```bash
cds compile db --to sql
```

**Expected:** two tables, `library_Publishers` and `library_Books`. Find `publisher_ID NVARCHAR(36)` in `library_Books`. Publishers has **no** books column: `books` has `on`, so it only searches (Excel sheet 3).

### Step 5: Sample data

In the second terminal, run `cds add data`. Replace the content of the two files it creates.

`db/data/library-Publishers.csv`:

```csv
ID,name,city,country
10000000-0000-4000-8000-000000000001,Penguin Books,London,United Kingdom
10000000-0000-4000-8000-000000000002,HarperCollins,New York,United States
10000000-0000-4000-8000-000000000003,Orient BlackSwan,Hyderabad,India
```

`db/data/library-Books.csv`:

```csv
ID,title,isbn,price,stock,status,publisher_ID
20000000-0000-4000-8000-000000000001,Good Omens,978-0-552-13703-4,450.00,4,Available,10000000-0000-4000-8000-000000000001
20000000-0000-4000-8000-000000000002,American Gods,978-0-380-78903-0,520.00,2,Available,10000000-0000-4000-8000-000000000002
20000000-0000-4000-8000-000000000003,Freakonomics,978-0-06-073132-5,399.00,0,Loaned,10000000-0000-4000-8000-000000000002
20000000-0000-4000-8000-000000000004,The Guide,978-81-250-2269-1,250.00,6,Available,10000000-0000-4000-8000-000000000003
20000000-0000-4000-8000-000000000005,Malgudi Days,978-81-250-2270-7,275.00,3,Available,10000000-0000-4000-8000-000000000003
20000000-0000-4000-8000-000000000006,Neverwhere,978-0-380-78901-6,480.00,1,Available,10000000-0000-4000-8000-000000000001
```

**Expected:** `init from db/data/library-Publishers.csv` and `init from db/data/library-Books.csv` in the terminal.

### Step 6: test.http

Create `test.http` in the project folder (next to `package.json`):

```http
@server = http://localhost:4004
@service = {{server}}/odata/v4/library

### M1. All books, with a count
GET {{service}}/Books?$count=true

### M2. One book with its publisher (managed to-one)
GET {{service}}/Books(20000000-0000-4000-8000-000000000001)?$select=title&$expand=publisher($select=name)

### M3. A publisher with all its books (unmanaged to-many)
GET {{service}}/Publishers(10000000-0000-4000-8000-000000000003)?$select=name&$expand=books($select=title)

### M4. Create a book (watch what gets saved)
POST {{service}}/Books
Content-Type: application/json

{
  "isbn": "111",
  "status": "Avialable",
  "publisher_ID": "10000000-0000-4000-8000-000000000001"
}

### M5. Change the stock of American Gods
PATCH {{service}}/Books(20000000-0000-4000-8000-000000000002)
Content-Type: application/json

{
  "stock": 5
}

### M6. Delete Neverwhere
DELETE {{service}}/Books(20000000-0000-4000-8000-000000000006)
```

**Expected results** (tested with cds 10.2)

| Request | Status | What you see |
| --- | --- | --- |
| M1 | 200 | `"@odata.count": 6` and six books |
| M2 | 200 | Good Omens with `"publisher": { "name": "Penguin Books" }` |
| M3 | 200 | Orient BlackSwan with The Guide and Malgudi Days |
| M4 | 201 | Saved, with `"title": null` and `"status": "Avialable"`. A book with no title and a typo. Tomorrow we fix that |
| M5 | 200 | Stock is now 5 |
| M6 | 204 | Deleted. Send it again: 404, because it's gone |

**Common errors:** no **Send Request** link means the REST Client extension is missing, or there's no `###` above the request. `ECONNREFUSED` means `cds watch` isn't running.

**Your turn:** write M7, which lists only the books of HarperCollins (`10000000-0000-4000-8000-000000000002`) with their titles. Hint: copy M3 and change the ID.

**Check yourself**

1. Why does `library_Books` have `publisher_ID`, but `library_Publishers` has no `books` column?
2. What would happen to M2 if you removed the line `publisher : Association to Publishers;`?

**Screenshot:** the answer of M3.

---

## Tuesday: Rules (about 45 minutes)

**Goal:** stop bad data. **Practise:** Concepts 2 to 5 (`@mandatory`, `default`, custom type, enum, aspect).

### The pain

Monday's M4 saved a book with no title and the status `Avialable`. `Decimal(10, 2)` will be needed again for every price. And if we add Libraries or Suppliers later, we'll copy city and country into each one.

### Step 1: common.cds

Create `db/common.cds`:

```cds
namespace library;

// Money with two decimals. Change it here, and it changes everywhere.
type Price : Decimal(10, 2);

// The only allowed values for a book's status
type BookStatus : String(20) enum {
  Available;
  Loaned;
  Lost;
}

// City and country, reused by any entity that has an address
aspect Address {
  city    : String(50);
  country : String(50);
}
```

### Step 2: Use it in the schema

Replace everything in `db/schema.cds`:

```cds
namespace library;

using { cuid, managed } from '@sap/cds/common';
using { library.Price, library.BookStatus, library.Address } from './common';

// A company that prints books
entity Publishers : cuid, managed, Address {
  name  : String(100) @mandatory;
  books : Association to many Books on books.publisher = $self;
}

// One book title in our library
entity Books : cuid, managed {
  title     : String(150) @mandatory;
  isbn      : String(20);
  price     : Price;
  stock     : Integer default 0;
  @assert.range
  status    : BookStatus default 'Available';
  publisher : Association to Publishers;
}
```

What changed:

- `title` and `name` are `@mandatory`.
- `stock` defaults to 0, and `status` to `Available`.
- `price` uses the custom type `Price`.
- `status` uses the enum `BookStatus`, and `@assert.range` makes CAP refuse anything else.
- Publishers gets `city` and `country` from the aspect `Address`. The CSV still works, because the field names are the same.

### Step 3: Prove it

Add these to `test.http`:

```http
### T1. No title: refused
POST {{service}}/Books
Content-Type: application/json

{
  "isbn": "111",
  "publisher_ID": "10000000-0000-4000-8000-000000000001"
}

### T2. A typo in the status: refused
POST {{service}}/Books
Content-Type: application/json

{
  "title": "Smoke and Mirrors",
  "status": "Avialable"
}

### T3. Three decimals in the price: refused
POST {{service}}/Books
Content-Type: application/json

{
  "title": "Smoke and Mirrors",
  "price": 350.505
}

### T4. A correct book: stock and status come from the defaults
POST {{service}}/Books
Content-Type: application/json

{
  "title": "Smoke and Mirrors",
  "price": 350.50,
  "publisher_ID": "10000000-0000-4000-8000-000000000002"
}

### T5. A publisher with no name: refused
POST {{service}}/Publishers
Content-Type: application/json

{
  "city": "Pune"
}
```

**Expected results** (tested with cds 10.2)

| Request | Status | Message |
| --- | --- | --- |
| T1 | 400 | `Provide the missing value.` with `"target": "title"` |
| T2 | 400 | `Enter one of the allowed values: Available, Loaned, Lost.` |
| T3 | 400 | `Value 350.505 is not a valid Decimal(10,2)` |
| T4 | 201 | `"stock": 0` and `"status": "Available"`, from the defaults |
| T5 | 400 | `Provide the missing value.` with `"target": "name"` |

Run `cds compile db --to sql` and find `stock INTEGER DEFAULT 0` and `status NVARCHAR(20) DEFAULT 'Available'` in `library_Books`. `Price` and `Address` have disappeared: they became plain columns.

**Common errors**

| You see | Fix |
| --- | --- |
| `Can't find local module './common'` | `common.cds` must be in the `db` folder, not in `db/data` |
| `Artifact "Price" has not been found` | The `using` line is missing, or `common.cds` doesn't start with `namespace library;` |
| T2 is saved anyway | `@assert.range` is missing above `status` |

**Your turn:** change `Price` to `Decimal(10, 3)` in `common.cds` only. Send T3 again: now it works. One change, every price follows. Change it back.

**Check yourself**

3. Send `"status": "available"` (small a). What happens, and why?
4. You send `"stock": 7` in a POST. Does the default 0 win?

**Screenshot:** the 400 answer of T2.

---

## Wednesday: Chapters, composition and a calculated field (about 45 minutes)

**Goal:** chapters that live and die with their book. **Practise:** Concepts 6 and 7, Excel sheet 6.

### Step 1: Chapters as an association first

Replace everything in `db/schema.cds`:

```cds
namespace library;

using { cuid, managed } from '@sap/cds/common';
using { library.Price, library.BookStatus, library.Address } from './common';

// A company that prints books
entity Publishers : cuid, managed, Address {
  name  : String(100) @mandatory;
  books : Association to many Books on books.publisher = $self;
}

// One book title in our library
entity Books : cuid, managed {
  title     : String(150) @mandatory;
  isbn      : String(20);
  price     : Price;
  stock     : Integer default 0;
  @assert.range
  status    : BookStatus default 'Available';
  publisher : Association to Publishers;
  chapters  : Association to many Chapters on chapters.book = $self;
}

// One chapter of a book
entity Chapters : cuid {
  number    : Integer;
  title     : String(100);
  startPage : Integer;
  endPage   : Integer;
  pages     : Integer;
  book      : Association to Books;
}
```

Add Chapters to `srv/library-service.cds`:

```cds
using library from '../db/schema';

service LibraryService {
  entity Publishers as projection on library.Publishers;
  entity Books      as projection on library.Books;
  entity Chapters   as projection on library.Chapters;
}
```

Create `db/data/library-Chapters.csv`:

```csv
ID,number,title,startPage,endPage,book_ID
50000000-0000-4000-8000-000000000001,1,In the Beginning,1,12,20000000-0000-4000-8000-000000000001
50000000-0000-4000-8000-000000000002,2,Eleven Years Ago,13,40,20000000-0000-4000-8000-000000000001
50000000-0000-4000-8000-000000000003,1,The Hidden Side,1,24,20000000-0000-4000-8000-000000000003
50000000-0000-4000-8000-000000000004,2,What Makes a Perfect Parent,25,58,20000000-0000-4000-8000-000000000003
```

### Step 2: The pain

Add these to `test.http` and send them in order:

```http
### W1. Good Omens with its chapters
GET {{service}}/Books(20000000-0000-4000-8000-000000000001)?$select=title&$expand=chapters($select=number,title,pages)

### W2. Delete Good Omens
DELETE {{service}}/Books(20000000-0000-4000-8000-000000000001)

### W3. Are its chapters still there?
GET {{service}}/Chapters?$filter=book_ID eq 20000000-0000-4000-8000-000000000001&$select=title

### W4. Create a book with a chapter, in one request
POST {{service}}/Books
Content-Type: application/json

{
  "ID": "20000000-0000-4000-8000-000000000098",
  "title": "Coraline",
  "chapters": [
    { "number": 1, "title": "Chapter One", "startPage": 1, "endPage": 20, "pages": 99 },
    { "number": 2, "title": "Chapter Two", "startPage": 21, "endPage": 45 }
  ]
}

### W5. Did the chapters arrive?
GET {{service}}/Books(20000000-0000-4000-8000-000000000098)?$select=title&$expand=chapters($select=number,pages)
```

**What you see** (tested with cds 10.2)

| Request | What you see |
| --- | --- |
| W1 | Two chapters, but `"pages": null` |
| W2 | 204, the book is deleted |
| W3 | Both chapters are still there. **Orphans**: chapters of a book that doesn't exist |
| W4 | 201, the book is saved |
| W5 | `"chapters": []`. The chapters we sent were silently ignored |

Three problems: orphans, lost chapters, and empty pages.

### Step 3: The fix

In `db/schema.cds`, change two lines:

```cds
  // in Books
  chapters  : Composition of many Chapters on chapters.book = $self;

  // in Chapters
  pages     : Integer = endPage - startPage + 1;
```

- `Composition` instead of `Association`: a chapter is **part of** its book.
- `pages` is now a **calculated field**: CAP works it out on every read.

Save. `cds watch` restarts with fresh data. Send W1 to W5 again.

**Expected results** (tested with cds 10.2)

| Request | What you see |
| --- | --- |
| W1 | `"pages": 12` and `"pages": 28` |
| W2 | 204 |
| W3 | `"value": []`. The chapters were deleted with the book (**cascade delete**) |
| W4 | 201 |
| W5 | Two chapters, `"pages": 20` and `"pages": 25`. **Deep insert** worked, and CAP ignored the `99` we sent |

Run `cds compile db --to sql`: `library_Chapters` has `book_ID`, exactly as before. Composition adds **no** column. Only CAP's behaviour changed.

**Your turn:** is each one an association or a composition? A book and its publisher. A book and its cover photo. An order and its invoice lines. A library member and the books they borrowed. Ask yourself: can the child live without the parent?

**Check yourself**

5. Why did the CSV file need no change when we switched to Composition?
6. Why is `pages` not in the CSV file?

**Screenshot:** the answer of W5 after the fix.

---

## Thursday: Authors, many-to-many (about 45 minutes)

**Goal:** a book has many authors, and an author writes many books. **Practise:** Concept 8, Excel sheet 5.

### Step 1: The model

Replace everything in `db/schema.cds`:

```cds
namespace library;

using { cuid, managed } from '@sap/cds/common';
using { library.Price, library.BookStatus, library.Address } from './common';

// A company that prints books
entity Publishers : cuid, managed, Address {
  name  : String(100) @mandatory;
  books : Association to many Books on books.publisher = $self;
}

// One book title in our library
entity Books : cuid, managed {
  title     : String(150) @mandatory;
  isbn      : String(20);
  price     : Price;
  stock     : Integer default 0;
  @assert.range
  status    : BookStatus default 'Available';
  publisher : Association to Publishers;
  chapters  : Composition of many Chapters on chapters.book = $self;
  authors   : Association to many BookAuthors on authors.book = $self;
}

// One chapter of a book
entity Chapters : cuid {
  number    : Integer;
  title     : String(100);
  startPage : Integer;
  endPage   : Integer;
  pages     : Integer = endPage - startPage + 1;
  book      : Association to Books;
}

// A person who writes books
entity Authors : cuid {
  name    : String(100) @mandatory;
  country : String(50);
  books   : Association to many BookAuthors on books.author = $self;
}

// Many-to-many: the link table. One row = one book + one author.
entity BookAuthors : cuid {
  book   : Association to Books;
  author : Association to Authors;
}
```

Replace `srv/library-service.cds`:

```cds
using library from '../db/schema';

service LibraryService {
  entity Publishers  as projection on library.Publishers;
  entity Books       as projection on library.Books;
  entity Chapters    as projection on library.Chapters;
  entity Authors     as projection on library.Authors;
  entity BookAuthors as projection on library.BookAuthors;
}
```

Create `db/data/library-Authors.csv`:

```csv
ID,name,country
30000000-0000-4000-8000-000000000001,Terry Pratchett,United Kingdom
30000000-0000-4000-8000-000000000002,Neil Gaiman,United Kingdom
30000000-0000-4000-8000-000000000003,Steven Levitt,United States
30000000-0000-4000-8000-000000000004,Stephen Dubner,United States
30000000-0000-4000-8000-000000000005,R. K. Narayan,India
```

Create `db/data/library-BookAuthors.csv`:

```csv
ID,book_ID,author_ID
40000000-0000-4000-8000-000000000001,20000000-0000-4000-8000-000000000001,30000000-0000-4000-8000-000000000001
40000000-0000-4000-8000-000000000002,20000000-0000-4000-8000-000000000001,30000000-0000-4000-8000-000000000002
40000000-0000-4000-8000-000000000003,20000000-0000-4000-8000-000000000002,30000000-0000-4000-8000-000000000002
40000000-0000-4000-8000-000000000004,20000000-0000-4000-8000-000000000003,30000000-0000-4000-8000-000000000003
40000000-0000-4000-8000-000000000005,20000000-0000-4000-8000-000000000003,30000000-0000-4000-8000-000000000004
40000000-0000-4000-8000-000000000006,20000000-0000-4000-8000-000000000004,30000000-0000-4000-8000-000000000005
40000000-0000-4000-8000-000000000007,20000000-0000-4000-8000-000000000005,30000000-0000-4000-8000-000000000005
40000000-0000-4000-8000-000000000008,20000000-0000-4000-8000-000000000006,30000000-0000-4000-8000-000000000002
```

Before you look at the SQL, answer: **which table gets the new columns?**

### Step 2: Look at the SQL

Run `cds compile db --to sql`:

- `library_BookAuthors` has `book_ID` and `author_ID`.
- `library_Books` and `library_Authors` have **no** link column.

The link columns live in the table in the middle.

### Step 3: Turn on the SQL log

Open `package.json` and add this block before the last `}` (add a comma after the block before it):

```json
"cds": {
  "log": {
    "levels": {
      "sql": "debug"
    }
  }
}
```

### Step 4: Follow the links

Add these to `test.http`:

```http
### H1. Good Omens and its authors
GET {{service}}/Books(20000000-0000-4000-8000-000000000001)?$select=title&$expand=authors($select=ID;$expand=author($select=name))

### H2. Neil Gaiman and his books (watch the terminal)
GET {{service}}/Authors(30000000-0000-4000-8000-000000000002)?$select=name&$expand=books($select=ID;$expand=book($select=title))

### H3. R. K. Narayan and his books
GET {{service}}/Authors(30000000-0000-4000-8000-000000000005)?$select=name&$expand=books($select=ID;$expand=book($select=title))
```

**Expected results** (tested with cds 10.2)

| Request | What you see |
| --- | --- |
| H1 | Good Omens, with Terry Pratchett and Neil Gaiman |
| H2 | Neil Gaiman, with Good Omens, American Gods and Neverwhere |
| H3 | R. K. Narayan, with The Guide and Malgudi Days |

After H2, look in the terminal for one long `SELECT`. Inside it, find these two parts:

```sql
... FROM LibraryService_BookAuthors as "$b" WHERE "$A".ID = "$b".author_ID ...
... FROM LibraryService_Books as "$b2" WHERE "$b".book_ID = "$b2".ID ...
```

In plain English:

1. In BookAuthors, find the rows whose `author_ID` is Neil Gaiman's ID. That's the `on books.author = $self` condition.
2. For each row, take `book_ID` and find that book. That's the managed association `book`.

That's how CAP finds them with no column in Books or Authors.

**Your turn:** add one row to `library-BookAuthors.csv` that says Terry Pratchett also wrote Neverwhere (`20000000-0000-4000-8000-000000000006`). Give it the ID `40000000-0000-4000-8000-000000000009`. Save, and send H2 for Terry Pratchett (`30000000-0000-4000-8000-000000000001`). Then remove the row again, because it isn't true.

**Check yourself**

7. Why can't we put an `author_ID` column in Books?
8. Which two requests from Monday used the same two kinds of links as H2?

**Screenshot:** the terminal with the `WHERE ... author_ID` part visible.

---

## Friday: Data checks, your own key, filters through links (about 45 minutes)

**Goal:** refuse broken links and bad values, and ask questions by name. **Practise:** Concepts 9 to 11, Excel sheet 8.

### The pain

Try this before you change anything:

```http
### F0. A book for a publisher that doesn't exist
POST {{service}}/Books
Content-Type: application/json

{
  "title": "Stardust",
  "publisher_ID": "10000000-0000-4000-8000-000000000099"
}
```

It's saved (201). There's no publisher `...099`. The database has no FOREIGN KEY, so nothing checked it.

### Step 1: The model

Replace everything in `db/schema.cds`:

```cds
namespace library;

using { cuid, managed } from '@sap/cds/common';
using { library.Price, library.BookStatus, library.Address } from './common';

// A company that prints books
entity Publishers : cuid, managed, Address {
  name  : String(100) @mandatory;
  books : Association to many Books on books.publisher = $self;
}

// One book title in our library
entity Books : cuid, managed {
  title     : String(150) @mandatory;
  @assert.format: '^[0-9-]{10,17}$'
  isbn      : String(20);
  price     : Price;
  @assert.range: [0, 999]
  stock     : Integer default 0;
  @assert.range
  status    : BookStatus default 'Available';
  @assert.target
  publisher : Association to Publishers;
  @assert.target
  language  : Association to Languages default 'EN';
  chapters  : Composition of many Chapters on chapters.book = $self;
  authors   : Association to many BookAuthors on authors.book = $self;
}

// One chapter of a book
entity Chapters : cuid {
  number    : Integer;
  title     : String(100);
  startPage : Integer;
  endPage   : Integer;
  pages     : Integer = endPage - startPage + 1;
  book      : Association to Books;
}

// A person who writes books
entity Authors : cuid {
  name    : String(100) @mandatory;
  country : String(50);
  books   : Association to many BookAuthors on books.author = $self;
}

// Many-to-many: the link table. One row = one book + one author.
entity BookAuthors : cuid {
  book   : Association to Books;
  author : Association to Authors;
}

// A list of languages, with a key we choose ourselves
entity Languages {
  key code : String(2);
  name     : String(50);
}
```

What's new:

- `@assert.target` on `publisher` and `language`: the record it points to must exist.
- `@assert.format` on `isbn`: only digits and dashes, 10 to 17 characters.
- `@assert.range: [0, 999]` on `stock`: no negative stock.
- `Languages` has its own key `code`. So `language : Association to Languages` creates the column `language_code`, not `language_ID`.

Replace `srv/library-service.cds`:

```cds
using library from '../db/schema';

service LibraryService {
  entity Publishers  as projection on library.Publishers;
  entity Books       as projection on library.Books;
  entity Chapters    as projection on library.Chapters;
  entity Authors     as projection on library.Authors;
  entity BookAuthors as projection on library.BookAuthors;
  entity Languages   as projection on library.Languages;
}
```

Create `db/data/library-Languages.csv`:

```csv
code,name
EN,English
HI,Hindi
TE,Telugu
TA,Tamil
```

Replace `db/data/library-Books.csv`. It has a new column at the end, `language_code`:

```csv
ID,title,isbn,price,stock,status,publisher_ID,language_code
20000000-0000-4000-8000-000000000001,Good Omens,978-0-552-13703-4,450.00,4,Available,10000000-0000-4000-8000-000000000001,EN
20000000-0000-4000-8000-000000000002,American Gods,978-0-380-78903-0,520.00,2,Available,10000000-0000-4000-8000-000000000002,EN
20000000-0000-4000-8000-000000000003,Freakonomics,978-0-06-073132-5,399.00,0,Loaned,10000000-0000-4000-8000-000000000002,EN
20000000-0000-4000-8000-000000000004,The Guide,978-81-250-2269-1,250.00,6,Available,10000000-0000-4000-8000-000000000003,EN
20000000-0000-4000-8000-000000000005,Malgudi Days,978-81-250-2270-7,275.00,3,Available,10000000-0000-4000-8000-000000000003,EN
20000000-0000-4000-8000-000000000006,Neverwhere,978-0-380-78901-6,480.00,1,Available,10000000-0000-4000-8000-000000000001,EN
```

### Step 2: Prove the checks

```http
### F1. A publisher that doesn't exist: now refused
POST {{service}}/Books
Content-Type: application/json

{
  "title": "Stardust",
  "publisher_ID": "10000000-0000-4000-8000-000000000099"
}

### F2. A broken ISBN
POST {{service}}/Books
Content-Type: application/json

{
  "title": "Stardust",
  "isbn": "ABC-123"
}

### F3. Negative stock
POST {{service}}/Books
Content-Type: application/json

{
  "title": "Stardust",
  "stock": -2
}

### F4. A language that doesn't exist
POST {{service}}/Books
Content-Type: application/json

{
  "title": "Stardust",
  "language_code": "XX"
}
```

**Expected results** (tested with cds 10.2)

| Request | Status | Message |
| --- | --- | --- |
| F1 | 400 | `Target with this key doesn't exist.` with `"target": "publisher_ID"` |
| F2 | 400 | `Enter a value matching the pattern ^[0-9-]{10,17}$.` |
| F3 | 400 | `Enter a value between 0 and 999.` |
| F4 | 400 | `Target with this key doesn't exist.` with `"target": "language_code"` |

### Step 3: Ask by name, and follow two links

```http
### F5. Books of Orient BlackSwan, by name
GET {{service}}/Books?$filter=publisher/name eq 'Orient BlackSwan'&$select=title

### F6. A book with its language
GET {{service}}/Books(20000000-0000-4000-8000-000000000004)?$select=title&$expand=language

### F7. A language by its own key
GET {{service}}/Languages('TE')

### F8. A publisher, its books, and each book's authors
GET {{service}}/Publishers(10000000-0000-4000-8000-000000000002)?$select=name&$expand=books($select=title;$expand=authors($select=ID;$expand=author($select=name)))

### F9. A correct new book: language comes from the default
POST {{service}}/Books
Content-Type: application/json

{
  "title": "Stardust",
  "isbn": "978-0-380-80455-9",
  "stock": 3,
  "publisher_ID": "10000000-0000-4000-8000-000000000002"
}
```

**Expected results** (tested with cds 10.2)

| Request | Status | What you see |
| --- | --- | --- |
| F5 | 200 | The Guide and Malgudi Days. `publisher/name` follows the link, then reads the name |
| F6 | 200 | `"language": { "code": "EN", "name": "English" }` |
| F7 | 200 | `{ "code": "TE", "name": "Telugu" }`. A text key goes in quotes |
| F8 | 200 | HarperCollins, then American Gods with Neil Gaiman, and Freakonomics with Steven Levitt and Stephen Dubner. Three levels in one request |
| F9 | 201 | `"language_code": "EN"` and `"status": "Available"`, from the defaults |

Run `cds compile db --to sql` and find `language_code NVARCHAR(2) DEFAULT 'EN'` in `library_Books`. Link name + `_` + the key name: `language` + `_` + `code`.

**Common errors**

| You see | Fix |
| --- | --- |
| `table library_Books has no column named language_code` | Your CSV has the column, but the schema doesn't have `language` yet. Save `schema.cds` |
| F5 returns nothing | Check the spelling and the capitals: `'Orient BlackSwan'` |
| F1 is still saved | `@assert.target` must be on the line directly above `publisher` |

**Your turn:** list all books in English with `$filter=language/name eq 'English'`. Then add Hindi as the language of one book in the CSV, and filter again.

**Check yourself**

9. Why is the column called `language_code` and not `language_ID`?
10. Why does F1 give a 400 from CAP, and not an error from the database?

**Screenshot:** the answer of F8.

---

## Answers to Check yourself

1. `publisher : Association to Publishers` is managed: CAP adds `publisher_ID` to the table where we wrote it, the child. `books` has `on`, so it's unmanaged: it only searches Books for rows whose `publisher_ID` matches. One publisher has many books, and many IDs can't fit in one cell.
2. CAP refuses to start: `books ... on books.publisher = $self` needs a `publisher` in Books. And M2 has nothing to expand.
3. 400. Enum values are case-sensitive: `Available`, not `available`.
4. No. A default is used only when you don't send the field. Your 7 is saved.
5. Composition adds no column. `book_ID` was already there because of `book : Association to Books` in Chapters.
6. A calculated field isn't stored. CAP calculates it on every read, so there's nothing to load.
7. A book can have two or more authors, and one cell holds only one value. The links go in a table in the middle, one row per book and author.
8. M3 (unmanaged to-many: search the child for my ID) and M2 (managed to-one: look up one ID). H2 does M3's search in BookAuthors, then M2's lookup for each row.
9. The key of Languages is `code`, not `ID`. The column name is always the link name + `_` + the key name of the target.
10. There's no FOREIGN KEY in the database. CAP checks the link in its own code, because of `@assert.target`, before it writes anything.
