import 'package:dio/dio.dart';

class EmployeeManagementApi {
  EmployeeManagementApi(this._dio);

  final Dio _dio;

  Future<dynamic> getEmployees() async {
    final response = await _dio.get('/api/v1/employees/');
    return response.data;
  }

  Future<dynamic> getEmployee(int employeeId) async {
    final response = await _dio.get('/api/v1/employees/$employeeId/');
    return response.data;
  }

  Future<dynamic> getAttendance(int employeeId) async {
    final response =
        await _dio.get('/api/v1/attendance/admin/$employeeId/');
    return response.data;
  }

  Future<dynamic> getShiftHistory(int employeeId) async {
    final response = await _dio.get(
      '/api/v1/shift-assignments/history/$employeeId/',
    );
    return response.data;
  }

  Future<dynamic> getDocuments(int employeeId) async {
    final response =
        await _dio.get('/api/v1/employees/$employeeId/documents/');
    return response.data;
  }
}
