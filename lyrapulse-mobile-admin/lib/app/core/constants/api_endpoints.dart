class ApiEndpoints {
  // Host mattum. '/api/v1' paths-la already irukku.
  static const String baseUrl = 'https://cz3hhsxq-8001.inc1.devtunnels.ms';

  // static const String baseUrl = 'http://192.168.1.4:8000';

  // Auth (admin)
  static const adminSendOtp = '/api/v1/auth/admin/send-otp/';
  static const adminVerifyOtp = '/api/v1/auth/admin/verify-otp/';
  static const tokenRefresh = '/api/v1/auth/token/refresh/';
  static const logout = '/api/v1/auth/logout/';
  static const me = '/api/v1/auth/me/';

  // Attendance (admin)
  static const attendanceAdmin = '/api/v1/attendance/admin/';
  static const attendanceSummary = '/api/v1/attendance/admin/summary/';
  static const attendancePolicyResolve = '/api/v1/attendance/policies/resolve/';
  static String attendanceOfEmployee(int id) => '/api/v1/attendance/admin/$id/';
  static String attendanceAdjustment(int employeeId, String date) =>
      '${attendanceAdmin}$employeeId/adjustments/$date/';
  static const attendanceManual = '/api/v1/attendance/admin/manual/';
  static String attendancePhoto(int id, String kind) =>
      '/api/v1/attendance/$id/photos/$kind/';

  // Employees
  static const employees = '/api/v1/employees/';
  static String employee(int id) => '/api/v1/employees/$id/';
  static const employeeFormAccess = '/api/v1/employees/form-access/';
  static const employeeTypes = '/api/v1/employee-types/';
  static const payrollGroups = '/api/v1/payroll-groups/';

  // Attendance permissions
  static const attendancePermissions = '/api/v1/attendance-permissions/';
  static const attendancePermissionsBulk =
      '/api/v1/attendance-permissions/bulk/';

  // Masters
  static const branches = '/api/v1/branches/';
  static String branchRadius(int id) =>
      '/api/v1/branches/$id/attendance-radius/';
  static const shifts = '/api/v1/shifts/';
  static String shift(int id) => '$shifts$id/';
  static const shiftAssignments = '/api/v1/shift-assignments/';
  static const shiftAssignmentsBulk = '/api/v1/shift-assignments/bulk/';
  static const departments = '/api/v1/departments/';
  static const designations = '/api/v1/designations/';

  // Leave approvals
  static const leaveApprovals = '/api/v1/leaves/approvals/';
  static String approveLeave(int id) => '$leaveApprovals$id/approve/';
  static String rejectLeave(int id) => '$leaveApprovals$id/reject/';
  static const adminLeaveMark = '/api/v1/leaves/admin/mark/';
  static const attendanceHolidays = '/api/v1/attendance/holidays/';
}
