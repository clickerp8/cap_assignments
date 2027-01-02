namespace hr;

using { cuid, managed } from '@sap/cds/common';

// N = New, A = Approved, R = Rejected
type LeaveStatus : String(1) enum {
  New      = 'N';
  Approved = 'A';
  Rejected = 'R';
}

entity Employees {
  key ID         : String(10);
      name       : String(100);
      department : String(50);
      jobTitle   : String(50);
      userId     : String(50);                // the login name of this employee
      manager    : Association to Employees;  // empty for HR and for managers
      salary     : Association to one Salaries on salary.employee = $self;
      leaves     : Association to many LeaveRequests on leaves.employee = $self;
}

entity Salaries {
  key ID            : String(10);
      employee      : Association to Employees;
      monthlySalary : Decimal(10, 2);         // in INR
}

entity LeaveRequests : cuid, managed {
  employee : Association to Employees @mandatory;
  fromDate : Date @mandatory;
  toDate   : Date @mandatory;
  reason   : String(200);
  status   : LeaveStatus default 'N';
}
