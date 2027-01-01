using { hotel as db } from '../db/schema';

service HotelService {
  entity Bookings as projection on db.Bookings;
  entity Invoices as projection on db.Invoices;
  @readonly entity RoomTypes as projection on db.RoomTypes;
  @readonly entity Rooms     as projection on db.Rooms;
  @readonly entity Guests    as projection on db.Guests;
}
