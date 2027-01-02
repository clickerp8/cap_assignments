import cds from '@sap/cds'

export default class HRService extends cds.ApplicationService {
  init() {
    const { LeaveRequests } = this.entities

    // HELPER: decide one leave request ('A' = approve, 'R' = reject)
    const decide = async (req, newStatus) => {
      const { ID } = req.params[0]                         // the request in the URL
      const leave = await SELECT.one.from(LeaveRequests, ID)
      if (!leave) return req.reject(404, 'Leave request not found')
      if (leave.status !== 'N') {
        return req.reject(409, `This request is already decided: status is ${leave.status}`)
      }
      await UPDATE(LeaveRequests, ID).with({ status: newStatus })
      return SELECT.one.from(LeaveRequests, ID)            // the changed request
    }

    this.on('approveLeave', 'LeaveRequests', (req) => decide(req, 'A'))
    this.on('rejectLeave',  'LeaveRequests', (req) => decide(req, 'R'))

    return super.init()
  }
}
