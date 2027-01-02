using { hr as db } from '../db/schema';

service HRService {
  entity Employees     as projection on db.Employees;
  entity Salaries      as projection on db.Salaries;
  entity LeaveRequests as projection on db.LeaveRequests actions {
    // New -> Approved
    action approveLeave() returns LeaveRequests;
    // New -> Rejected
    action rejectLeave()  returns LeaveRequests;
  };
}

// the status changes only through the two actions
annotate HRService.LeaveRequests with {
  status @readonly;
};
