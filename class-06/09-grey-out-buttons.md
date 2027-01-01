# Class 6, Topic 9: Fiori extras, grey out buttons that don't fit

[← Topic 8: GET vs POST, why reads and writes are kept apart](08-get-vs-post.md) · [All topics](README.md) · Next: [Topic 10: Homework, Hotel Sagar wants three more things](10-homework.md) →

**New terms**
- **`@Core.OperationAvailable`:** an annotation that tells Fiori **when** an action's button may be pressed. Otherwise the button is grey.
- **`$self`:** in an annotation, "this record", here the booking the button is for.

---

## 9.1 The story

Open **BK-2026-001** (Ananya, already checked out). All three buttons are active: Check in, Cancel booking, Check out. Press one, and you get an Error popup. The rule works, but the receptionist only learns it **after** clicking.

Better: grey out buttons that make no sense for this booking.

| Status | Check in | Cancel booking | Check out |
| --- | --- | --- | --- |
| B Booked | ✓ | ✓ | grey |
| I Checked in | grey | grey | ✓ |
| O, C, N (finished) | grey | grey | grey |

## 9.2 Step 1: one line per action

In `srv/annotations.cds`, in the `annotate HotelService.Bookings with actions { }` block, add a line above each action:

```cds
annotate HotelService.Bookings with actions {
  @Common.SideEffects: { TargetProperties: ['in/status'] }
  @Core.OperationAvailable: ( $self.status = 'B' )
  checkIn;
  @Common.SideEffects: { TargetProperties: ['in/status', 'in/cancelReason', 'in/cancelFee'] }
  @Core.OperationAvailable: ( $self.status = 'B' )
  cancel ( reason @title: 'Reason' @UI.MultiLineText );
  @Common.SideEffects: { TargetProperties: ['in/status'], TargetEntities: ['in/invoices'] }
  @Core.OperationAvailable: ( $self.status = 'I' )
  checkOut;
};
```

- `( $self.status = 'B' )`: "available when this booking's status is B". The **brackets** are needed.
- In `$metadata` it becomes `<Path>in/status</Path>` equal to `<String>B</String>`: `$self` turns into `in`, the action's hidden parameter.
- These lines go **next to** the side effects, so each action keeps all its Fiori settings in one place.

## 9.3 Try it

Save, open the Fiori preview:

| Booking | Check in | Cancel booking | Check out | Screenshot |
| --- | --- | --- | --- | --- |
| BK-2026-004 Rohan (B) | active | active | **grey** | `images/topic-09-booked.png` |
| BK-2026-002 Vikram (I) | **grey** | **grey** | active | `images/topic-09-checked-in.png` |
| BK-2026-001 Ananya (O) | **grey** | **grey** | **grey** | `images/topic-09-checked-out.png` |

- **On the list:** select Vikram's row. Only **Check out** becomes active (`images/topic-09-list-selected.png`). **Mark no-shows** stays active, it isn't about one row.
- **After a click:** on Rohan's page press **Check in**. Status becomes `I`, and at once Check in and Cancel go grey and Check out becomes active. The side effects re-read `status`, and Fiori re-checks the rule.

## 9.4 Grey is not enough: keep the checks in the handlers

`@Core.OperationAvailable` only changes the **screen**. `test.http`, a mobile app or another system doesn't care about grey buttons:

```http
### 48. Check out Rohan, who is only Booked (button is grey in Fiori)
POST {{svc}}/Bookings(b1000000-0000-4000-8000-000000000004)/checkOut
Content-Type: application/json

{}
```

Result: still `409` "… cannot be checked out: status is B", from our handler.

> **The annotation helps the user. The handler protects the data.** Keep both.

## 9.5 Files at the end of this topic

**`srv/annotations.cds`**
```cds
using { HotelService } from './hotel-service';

annotate HotelService.Bookings with {
  bookingNo    @title: 'Booking No';
  guest        @title: 'Guest';
  room         @title: 'Room';
  checkInDate  @title: 'Check-in';
  checkOutDate @title: 'Check-out';
  guests       @title: 'Guests';
  status       @title: 'Status';
};

annotate HotelService.Invoices with {
  invoiceNo  @title: 'Invoice No';
  nights     @title: 'Nights';
  roomAmount @title: 'Room Amount (INR)';
  tax        @title: 'Tax (INR)';
  total      @title: 'Total (INR)';
};

annotate HotelService.Bookings with @(
  UI.HeaderInfo: {
    TypeName      : 'Booking',
    TypeNamePlural: 'Bookings',
    Title         : { Value: bookingNo },
    Description   : { Value: guest.name }
  },
  UI.SelectionFields: [ status, room_number, checkInDate ],
  UI.LineItem: [
    { Value: bookingNo },
    { Value: guest.name, Label: 'Guest' },
    { Value: room_number, Label: 'Room' },
    { Value: room.type.name, Label: 'Room Type' },
    { Value: checkInDate },
    { Value: checkOutDate },
    { Value: status },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkIn', Label: 'Check in' },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.cancel',  Label: 'Cancel booking' },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkOut', Label: 'Check out' },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.EntityContainer/markNoShows', Label: 'Mark no-shows' }
  ],
  UI.FieldGroup #Main: { Data: [
    { Value: guest_ID, Label: 'Guest' },
    { Value: room_number, Label: 'Room' },
    { Value: checkInDate },
    { Value: checkOutDate },
    { Value: guests },
    { Value: status },
    { Value: cancelReason },
    { Value: cancelFee }
  ]},
  UI.Facets: [
    { $Type: 'UI.ReferenceFacet', Label: 'General',  Target: '@UI.FieldGroup#Main' },
    { $Type: 'UI.ReferenceFacet', Label: 'Invoices', Target: 'invoices/@UI.LineItem' }
  ]
);

annotate HotelService.Invoices with @(
  UI.LineItem: [
    { Value: invoiceNo },
    { Value: nights },
    { Value: roomAmount },
    { Value: tax },
    { Value: total }
  ]
);
// Fiori: Create and Edit buttons need draft
annotate HotelService.Bookings with @odata.draft.enabled;
annotate HotelService.Bookings with {
  bookingNo @readonly;   // given by our handler
};


// buttons on the object page (top right)
annotate HotelService.Bookings with @(
  UI.Identification: [
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkIn', Label: 'Check in' },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.cancel',  Label: 'Cancel booking' },
    { $Type: 'UI.DataFieldForAction', Action: 'HotelService.checkOut', Label: 'Check out' }
  ]
);

annotate HotelService.Bookings with {
  cancelReason @title: 'Cancel Reason';
  cancelFee    @title: 'Cancel Fee (INR)';
};

// the popup field, and refresh the booking after each action
annotate HotelService.Bookings with actions {
  @Common.SideEffects: { TargetProperties: ['in/status'] }
  @Core.OperationAvailable: ( $self.status = 'B' )
  checkIn;
  @Common.SideEffects: { TargetProperties: ['in/status', 'in/cancelReason', 'in/cancelFee'] }
  @Core.OperationAvailable: ( $self.status = 'B' )
  cancel ( reason @title: 'Reason' @UI.MultiLineText );
  @Common.SideEffects: { TargetProperties: ['in/status'], TargetEntities: ['in/invoices'] }
  @Core.OperationAvailable: ( $self.status = 'I' )
  checkOut;
};

// unbound action: refresh the whole Bookings list afterwards
annotate HotelService.markNoShows with @(
  Common.SideEffects: { TargetEntities: ['/HotelService.EntityContainer/Bookings'] }
);
```

---

**Common mistakes**
- **No brackets:** `@Core.OperationAvailable: $self.status = 'B'` gives a compile error ("Mismatched '='"). Write `( $self.status = 'B' )`.
- **`in.status` instead of `$self.status`:** compile error, `in` is a reserved word in CDS. Write `$self`; CAP turns it into `in/status` in `$metadata`.
- **Buttons don't change after a click:** the side effects for that action are missing, so Fiori doesn't know the status changed.
- **Removing the status check from the handler "because the button is grey":** request 48 would then check out a guest who never arrived.

---

[← Topic 8: GET vs POST, why reads and writes are kept apart](08-get-vs-post.md) · [All topics](README.md) · Next: [Topic 10: Homework, Hotel Sagar wants three more things](10-homework.md) →
