using { HRService } from './hr-service';

// labels
annotate HRService.Employees with {
  ID         @title: 'Employee No';
  name       @title: 'Name';
  department @title: 'Department';
  jobTitle   @title: 'Job Title';
  userId     @title: 'Login Name';
};
annotate HRService.Salaries with {
  monthlySalary @title: 'Monthly Salary (INR)';
};
annotate HRService.LeaveRequests with {
  fromDate @title: 'From';
  toDate   @title: 'To';
  reason   @title: 'Reason';
  status   @title: 'Status';
};

// list pages
annotate HRService.Employees with @(
  UI.HeaderInfo: { TypeName: 'Employee', TypeNamePlural: 'Employees', Title: { Value: name } },
  UI.LineItem: [
    { Value: ID },
    { Value: name },
    { Value: department },
    { Value: jobTitle },
    { Value: manager.name, Label: 'Manager' }
  ]
);
annotate HRService.Salaries with @(
  UI.HeaderInfo: { TypeName: 'Salary', TypeNamePlural: 'Salaries', Title: { Value: employee.name } },
  UI.LineItem: [
    { Value: employee.name, Label: 'Employee' },
    { Value: employee.department, Label: 'Department' },
    { Value: monthlySalary }
  ]
);
annotate HRService.LeaveRequests with @(
  UI.HeaderInfo: {
    TypeName      : 'Leave Request',
    TypeNamePlural: 'Leave Requests',
    Title         : { Value: employee.name },
    Description   : { Value: reason }
  },
  UI.SelectionFields: [ status, fromDate ],
  UI.LineItem: [
    { Value: employee.name, Label: 'Employee' },
    { Value: employee.manager.name, Label: 'Manager' },
    { Value: fromDate },
    { Value: toDate },
    { Value: reason, ![@UI.Importance]: #High },   // High = show it on small screens too
    { Value: status, ![@UI.Importance]: #High },
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.approveLeave', Label: 'Approve' },
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.rejectLeave',  Label: 'Reject' }
  ],
  UI.Identification: [
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.approveLeave', Label: 'Approve' },
    { $Type: 'UI.DataFieldForAction', Action: 'HRService.rejectLeave',  Label: 'Reject' }
  ],
  UI.FieldGroup #Main: { Data: [
    { Value: employee.name, Label: 'Employee' },
    { Value: employee.department, Label: 'Department' },
    { Value: fromDate },
    { Value: toDate },
    { Value: reason },
    { Value: status }
  ]},
  UI.Facets: [
    { $Type: 'UI.ReferenceFacet', Label: 'General', Target: '@UI.FieldGroup#Main' }
  ]
);

// read the status again after each button
annotate HRService.LeaveRequests with actions {
  @Common.SideEffects: { TargetProperties: ['in/status'] }
  approveLeave;
  @Common.SideEffects: { TargetProperties: ['in/status'] }
  rejectLeave;
};
