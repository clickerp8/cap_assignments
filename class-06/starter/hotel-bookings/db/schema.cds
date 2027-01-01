namespace hotel;

using { cuid, managed } from '@sap/cds/common';

// B = Booked, I = Checked in, O = Checked out, C = Cancelled, N = No-show
type BookingStatus : String(1) enum {
  Booked     = 'B';
  CheckedIn  = 'I';
  CheckedOut = 'O';
  Cancelled  = 'C';
  NoShow     = 'N';
}

entity RoomTypes {
  key code      : String(10);
      name      : String(50);
      rate      : Decimal(10, 2);   // price for one night, in INR
      maxGuests : Integer;
}

entity Rooms {
  key number : String(5);
      type   : Association to RoomTypes;
      floor  : Integer;
}

entity Guests {
  key ID    : String(10);
      name  : String(100) @mandatory;
      phone : String(20);
      email : String(100);
}

entity Bookings : cuid, managed {
  bookingNo    : String(20);        // filled by code: BK-2027-001, ...
  guest        : Association to Guests;
  room         : Association to Rooms;
  checkInDate  : Date @mandatory;
  checkOutDate : Date @mandatory;
  guests       : Integer default 1;
  status       : BookingStatus default 'B';
  invoices     : Association to many Invoices on invoices.booking = $self;
}

entity Invoices : cuid, managed {
  invoiceNo  : String(20);
  booking    : Association to Bookings;
  nights     : Integer;
  roomAmount : Decimal(10, 2);      // nights x rate
  tax        : Decimal(10, 2);      // sample rule for class: 12% of roomAmount
  total      : Decimal(10, 2);      // roomAmount + tax
}
