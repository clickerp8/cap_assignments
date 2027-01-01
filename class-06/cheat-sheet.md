# Cheat sheet: CAP actions and functions

Tested with `@sap/cds` 10.2.3 (Node.js) on the hotel-bookings project. Examples use `HotelService` at `/odata/v4/hotel`.

---

## Where you meet them in real projects

| Area | Examples | Usually |
| --- | --- | --- |
| **Workflow transitions** (status steps) | submit, approve, reject, cancel, release, check in, check out | bound actions |
| **Document processing** | post goods receipt, create invoice from order, copy a document | bound actions |
| **Mass and period operations** | close posting period, night audit (mark no-shows), recalculate all prices | unbound actions |
| **Integration** | send to payment gateway, send order to S/4HANA, send an email | actions |
| **Calculations and checks** | price quote, tax for an amount, credit check, "can this be checked in?" | functions |
| **Search and reports with inputs** | free rooms between two dates, today's arrivals, revenue per month | functions |

## Why we need them

| # | Reason | What it means | Hotel example |
| --- | --- | --- | --- |
| 1 | **Intent and semantics** | the call says **what** the user means, not which field changed | `checkIn`, not "status = I" |
| 2 | **Encapsulated business logic** | all rules of one step live in **one** handler | "only Booked can check in" sits inside `checkIn` |
| 3 | **Non-CRUD results** | an operation can take its own inputs and return its own answer | `cancel(reason)` returns the fee; `checkOut` returns the invoice |
| 4 | **Transactional atomicity** | all changes of one call are saved together, or none | check-out writes the invoice **and** sets the status, or neither |
| 5 | **Fine-grained authorization** | each operation can get its own permission | only the cashier may `checkOut` (a later class) |
| 6 | **Correct HTTP semantics** | reads are GET (safe, cacheable), changes are POST | a link in a chat can't check anyone in |
| 7 | **First-class Fiori elements support** | Fiori makes buttons, popups for parameters, and greys out buttons by annotation | a **Check in** button, a **Reason** popup for cancel |

**Atomicity** means "all or nothing": if anything fails in the middle, nothing of that call is saved.

---

## 1. Which one do I need? Two questions

**Rule of thumb:** if calling it **changes** something, make it an **action**. If it only **answers** a question, make it a **function**.


```
            Does it CHANGE data?
              /            \
            yes             no
             |               |
          ACTION          FUNCTION
          (POST)            (GET)
             \              /
       Is it about ONE record?
              /        \
            yes         no
             |           |
           BOUND      UNBOUND
```

| | Bound (one record) | Unbound (whole service) |
| --- | --- | --- |
| **Action** (changes, POST) | `checkIn`, `cancel(reason)`, `checkOut` | `markNoShows` |
| **Function** (reads, GET) | `quote(from, to)` on a room type | `availableRooms(from, to)` |

Quick test: *"Could a link in a chat safely trigger it?"* Yes: function. No: action.

---

## 2. CDS syntax

```cds
service HotelService {

  // BOUND: inside the entity, in an actions { } block (functions too)
  entity Bookings as projection on db.Bookings actions {
    action checkIn() returns Bookings;                              // no parameter
    action cancel(reason : String not null) returns CancelResult;   // required parameter
    action checkOut() returns Invoices;                             // returns another entity
  };
  @readonly entity RoomTypes as projection on db.RoomTypes actions {
    function quote(from : Date not null, to : Date not null) returns Quote;
  };

  // UNBOUND: directly in the service
  action   markNoShows() returns many Bookings;                     // a list
  function availableRooms(from : Date not null, to : Date not null,
                          guests : Integer) returns many AvailableRoom;  // guests is optional

  // result types of our own
  type CancelResult { bookingNo : String; fee : Decimal(10,2); message : String; }
}
```

| Part | Options |
| --- | --- |
| keyword | `action` (changes) or `function` (reads) |
| parameters | `name : Type`; `not null` = required; without = optional |
| `returns` | an entity (`Bookings`), a `type` of your own, `many …` for a list, or nothing (answer `204`) |
| mind the `;` | after the closing `}` of `actions { … }` |

---

## 3. Handler syntax (`srv/hotel-service.js`)

```js
// BOUND: event name + entity
this.on('checkIn', 'Bookings', async (req) => {
  const { ID } = req.params[0]        // WHICH record: the key from the URL
  const { reason } = req.data         // WHAT the caller says: the parameters
  ...
  return result                       // what "returns" promised
})

// UNBOUND: event name only
this.on('markNoShows', async (req) => { ... })
```

| | Where it comes from | Example |
| --- | --- | --- |
| `req.params[0]` | the record in the URL (bound only) | `{ ID: 'b1…004' }`, `{ code: 'DLX' }` |
| `req.data` | parameters: body (action) or URL (function) | `{ reason: 'Flight cancelled' }` |
| `req.reject(409, '…')` | stop with an error | wrong status |
| `req.info('…')` | a message with the answer; Fiori shows a popup | "Cancelled free of charge" |
| `req.http?.res.set(…)` | set an HTTP header, e.g. `Cache-Control` | functions only |

**Pattern for every action:** read the record, `404` if missing, **check the state** (`409`), do the work, return the result. Checking the state makes retries safe.

---

## 4. Calling them (`test.http`)

| Kind | Method | URL | Body |
| --- | --- | --- | --- |
| bound action | POST | `{{svc}}/Bookings(<ID>)/checkIn` | `{}` or `{ "reason": "…" }` |
| unbound action | POST | `{{svc}}/markNoShows` | `{}` |
| bound function | GET | `{{svc}}/RoomTypes('DLX')/quote(from=2027-01-03,to=2027-01-05)` | none |
| unbound function | GET | `{{svc}}/availableRooms(from=2027-01-03,to=2027-01-05)` | none |

- Always send `Content-Type: application/json` with a POST.
- UUID keys without quotes, string keys with quotes: `Bookings(b1…004)`, `RoomTypes('DLX')`.
- Dates as `YYYY-MM-DD`. Function parameters by name: `from=…,to=…`.
- The long name works too: `…/Bookings(<ID>)/HotelService.checkIn`.

---

## 5. How to identify them in `$metadata`

| You see | It is |
| --- | --- |
| `<Action Name="checkIn" IsBound="true">` + `<Parameter Name="in" …>` | bound action (`in` = the record) |
| `<Action … IsBound="false">` + `<ActionImport …>` | unbound action |
| `<Function Name="quote" IsBound="true">` | bound function |
| `<Function … IsBound="false">` + `<FunctionImport …>` | unbound function |
| `Nullable="false"` on a parameter | `not null` (required) |
| `<ReturnType Type="Collection(…)">` | `returns many` |

---

## 6. Fiori annotations (`srv/annotations.cds`)

```cds
// buttons: on the list (UI.LineItem) and on the object page (UI.Identification)
{ $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkIn', Label: 'Check in' }                 // bound
{ $Type: 'UI.DataFieldForAction', Action: 'HotelService.EntityContainer/markNoShows', Label: 'Mark no-shows' } // unbound

// per bound action: refresh, when available, popup label
annotate HotelService.Bookings with actions {
  @Common.SideEffects: { TargetProperties: ['in/status'], TargetEntities: ['in/invoices'] }
  @Core.OperationAvailable: ( $self.status = 'I' )
  checkOut;
  @Common.SideEffects: { TargetProperties: ['in/status', 'in/cancelReason', 'in/cancelFee'] }
  @Core.OperationAvailable: ( $self.status = 'B' )
  cancel ( reason @title: 'Reason' @UI.MultiLineText );
};

// unbound action: refresh the whole list
annotate HotelService.markNoShows with @(
  Common.SideEffects: { TargetEntities: ['/HotelService.EntityContainer/Bookings'] }
);
```

| Annotation | Does |
| --- | --- |
| `UI.DataFieldForAction` | shows a button; full name needed |
| parameter on the action | Fiori asks for it in a **popup**, automatically |
| `@title`, `@UI.MultiLineText` on a parameter | popup label, big text box |
| `@Common.SideEffects` | re-read fields (`TargetProperties`) or lists (`TargetEntities`) after the click |
| `@Core.OperationAvailable: ( $self.… )` | button grey unless the condition is true; brackets required |
| `@odata.draft.enabled` | Create and Edit buttons (draft) |

Functions as buttons: Fiori calls them but has no place to show the result. Use them from code and other apps.

---

## 7. GET vs POST rules

| | Function (GET) | Action (POST) |
| --- | --- | --- |
| Safe (changes nothing) | yes | no |
| Idempotent (twice = once) | yes | only if you check the state first |
| May be cached | yes, if you allow it (`Cache-Control`); CAP sends none by default | never |
| Link / preview / robot can trigger it | yes, harmless | no (`405` on GET) |

---

## 8. Error codes you'll meet

| Code | Message (CAP 10.2.3) | Cause |
| --- | --- | --- |
| `400 ASSERT_MANDATORY` | "Provide the missing value." | a `not null` parameter is missing or empty |
| `400` | "Property "text" does not exist in cancel" | wrong parameter name in the body |
| `400` | "Function "quote" must be called on a single instance of …" | bound function called without a key |
| `404` | "Invalid resource path …" | wrong URL, wrong date format, unnamed function parameters |
| `405` | "Method Not Allowed" | GET on an action or POST on a function |
| `501` | "has no handler for "checkIn HotelService.Bookings"" | CDS is there, JS handler missing or misspelt (or `'Bookings'` given for an unbound action) |
| `409` | our own `req.reject(409, …)` | the record is in the wrong state |

---

## 9. Things to remember

- `@readonly` stops the **client**, not your action: `UPDATE` inside an action still works.
- `UPDATE` inside an action goes straight to the database: your `before UPDATE` handlers don't run.
- An action runs in **one transaction**: if it fails halfway, nothing is saved.
- Grey buttons help users; **checks in the handler** protect the data. Keep both.
- Same code, two ways in: `test.http` and the Fiori button call the **same** handler.
