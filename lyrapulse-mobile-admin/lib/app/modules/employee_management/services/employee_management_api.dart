import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';

class EmployeeManagementApi {
  EmployeeManagementApi(this._dio);

  final Dio _dio;

  Future<dynamic> getEmployeeFormAccess() async {
    final response = await _dio.get(ApiEndpoints.employeeFormAccess);
    return response.data;
  }

  Future<dynamic> getEmployees() async {
    final response = await _dio.get(ApiEndpoints.employees);
    return response.data;
  }

  Future<dynamic> getEmployee(int employeeId) async {
    final response = await _dio.get(ApiEndpoints.employee(employeeId));
    return response.data;
  }

  Future<dynamic> getBranches({bool includeInactive = false}) async {
    final response = await _dio.get(
      ApiEndpoints.branches,
      queryParameters: _optionQuery(includeInactive),
    );
    return response.data;
  }

  Future<dynamic> getDepartments({bool includeInactive = false}) async {
    final response = await _dio.get(
      ApiEndpoints.departments,
      queryParameters: _optionQuery(includeInactive),
    );
    return response.data;
  }

  Future<dynamic> getDesignations({bool includeInactive = false}) async {
    final response = await _dio.get(
      ApiEndpoints.designations,
      queryParameters: _optionQuery(includeInactive),
    );
    return response.data;
  }

  Future<dynamic> getEmployeeTypes({bool includeInactive = false}) async {
    final response = await _dio.get(
      ApiEndpoints.employeeTypes,
      queryParameters: _optionQuery(includeInactive),
    );
    return response.data;
  }

  Future<dynamic> getPayrollGroups({bool includeInactive = false}) async {
    final response = await _dio.get(
      ApiEndpoints.payrollGroups,
      queryParameters: _optionQuery(includeInactive),
    );
    return response.data;
  }

  Future<dynamic> updateEmployee(
    int employeeId,
    Map<String, dynamic> body,
  ) async {
    final response = await _dio.patch(
      ApiEndpoints.employee(employeeId),
      data: body,
    );
    return response.data;
  }

  Future<dynamic> createEmployee(Map<String, dynamic> body) async {
    final response = await _dio.post(ApiEndpoints.employees, data: body);
    return response.data;
  }

  Future<dynamic> updateAttendancePermissions(
    int employeeId,
    Map<String, bool> permissions,
  ) async {
    final response = await _dio.patch(
      '${ApiEndpoints.attendancePermissions}$employeeId/',
      data: permissions,
    );
    return response.data;
  }

  Future<dynamic> uploadEmployeeDocument(
    int employeeId, {
    required String docType,
    required String side,
    required String fileName,
    required List<int> bytes,
  }) async {
    final body = FormData.fromMap({
      'doc_type': docType,
      'side': side,
      'file': MultipartFile.fromBytes(bytes, filename: fileName),
    });
    final response = await _dio.post(
      '${ApiEndpoints.employee(employeeId)}documents/',
      data: body,
    );
    return response.data;
  }

  Future<dynamic> getAttendance(int employeeId, {String? date}) async {
    final response = await _dio.get(
      '${ApiEndpoints.attendanceAdmin}$employeeId/',
      queryParameters: date == null ? null : {'date': date},
    );
    return response.data;
  }

  Future<dynamic> resolveAttendancePolicy({
    required int employeeId,
    required String workDate,
  }) async {
    final response = await _dio.get(
      ApiEndpoints.attendancePolicyResolve,
      queryParameters: {
        'employee_id': employeeId,
        'work_date': workDate,
      },
    );
    return response.data;
  }

  Future<dynamic> getAttendanceLog({
    required int employeeId,
    int? branchId,
    required String startDate,
    required String endDate,
    required String selectedDate,
  }) async {
    final response = await _dio.get(
      '${ApiEndpoints.attendanceAdmin}log/',
      queryParameters: {
        'employee_id': employeeId,
        if (branchId != null) 'branch_id': branchId,
        'start_date': startDate,
        'end_date': endDate,
        'selected_date': selectedDate,
      },
    );
    return response.data;
  }

  Future<dynamic> getLeaveApprovals({
    required int page,
    required int pageSize,
    required String search,
  }) async {
    final response = await _dio.get(
      ApiEndpoints.leaveApprovals,
      queryParameters: {
        'status': 'APPROVED',
        'page': page,
        'page_size': pageSize,
        'search': search,
      },
    );
    return response.data;
  }

  Future<dynamic> getAttendanceHolidays() async {
    final response = await _dio.get(ApiEndpoints.attendanceHolidays);
    return response.data;
  }

  Future<dynamic> addAttendancePunch({
    required int employeeId,
    required int branchId,
    required String attendanceDate,
    required String action,
    required String time,
    required String reason,
  }) async {
    final response = await _dio.post(
      '${ApiEndpoints.attendanceAdmin}log/punches/',
      data: {
        'employee_id': employeeId,
        'branch_id': branchId,
        'attendance_date': attendanceDate,
        'action': action,
        'time': time,
        'reason': reason,
      },
    );
    return response.data;
  }

  Future<dynamic> applyAttendanceAdjustment({
    required int employeeId,
    required String attendanceDate,
    required String code,
    required String reason,
  }) async {
    final response = await _dio.post(
      '${ApiEndpoints.attendanceAdmin}bulk-adjustments/save/',
      data: {
        'changes': [
          {
            'employee_id': employeeId,
            'attendance_date': attendanceDate,
            'code': code,
            'reason': reason,
          },
        ],
      },
    );
    return response.data;
  }

  Future<dynamic> removeAttendanceAdjustment({
    required int employeeId,
    required String attendanceDate,
  }) async {
    final response = await _dio.delete(
      ApiEndpoints.attendanceAdjustment(employeeId, attendanceDate),
    );
    return response.data;
  }

  Future<dynamic> markEmployeeLeave({
    required int employeeId,
    required String startDate,
    required String endDate,
    required String leaveType,
    required String duration,
    required String reason,
  }) async {
    final response = await _dio.post(
      ApiEndpoints.adminLeaveMark,
      data: {
        'employee_id': employeeId,
        'leave_type': leaveType,
        'start_date': startDate,
        'end_date': endDate,
        'duration': duration,
        'reason': reason,
      },
    );
    return response.data;
  }

  Future<dynamic> getShiftHistory(
    int employeeId, {
    int? page,
    int? pageSize,
  }) async {
    final response = await _dio.get(
      '/api/v1/shift-assignments/history/$employeeId/',
      queryParameters: {
        if (page != null) 'page': page,
        if (pageSize != null) 'page_size': pageSize,
      },
    );
    return response.data;
  }

  Future<dynamic> getShift(int shiftId) async {
    final response = await _dio.get(ApiEndpoints.shift(shiftId));
    return response.data;
  }

  Future<dynamic> getDocuments(int employeeId) async {
    final response = await _dio.get('/api/v1/employees/$employeeId/documents/');
    return response.data;
  }

  Map<String, String>? _optionQuery(bool includeInactive) =>
      includeInactive ? {'include_inactive': 'true'} : null;
}
