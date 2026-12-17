import '../../core/constants/api_endpoints.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/token_storage.dart';
import '../../core/utils/helpers.dart';

/// Ella admin API call-um inga.
class AdminRepository {
  final ApiClient api;
  final TokenStorage tokens;
  AdminRepository(this.api, this.tokens);

  /// {data: {...}} wrapper irundha adhukkulla irukkarathai edukkum.
  Map<String, dynamic> _map(dynamic d) {
    if (d is! Map) return {};
    return Map<String, dynamic>.from(d['data'] is Map ? d['data'] : d);
  }

  /// Top-level + data rendaiyum merge pannum (OTP rendu idathula vandhaalum kidaikkum).
  Map<String, dynamic> _flat(dynamic d) {
    if (d is! Map) return {};
    final m = Map<String, dynamic>.from(d);
    if (d['data'] is Map) m.addAll(Map<String, dynamic>.from(d['data']));
    return m;
  }

  // ---- Auth ----
  Future<Map<String, dynamic>> sendOtp(String identifier) async =>
      _flat(await api.post('/api/v1/auth/admin/send-otp/',
          data: {'identifier': identifier}));

  Future<void> verifyOtp(String identifier, String otp) async {
    final m = _flat(await api.post('/api/v1/auth/admin/verify-otp/',
        data: {'identifier': identifier, 'otp': otp}));
    final t = m['tokens'] is Map ? Map<String, dynamic>.from(m['tokens']) : m;
    final access = pick(t, ['access', 'access_token', 'token']);
    if (access == null) throw Exception('Login response-la token illa');
    await tokens.save(
        '$access', pick(t, ['refresh', 'refresh_token'])?.toString());
  }

  Future<Map<String, dynamic>> me() async {
    final m = _map(await api.get(ApiEndpoints.me));
    if (m['user'] is Map) return Map<String, dynamic>.from(m['user']);
    return m;
  }

  Future<void> logout() async {
    try {
      await api.post(ApiEndpoints.logout, data: {'refresh': tokens.refresh});
    } catch (_) {}
    await tokens.clear();
  }

  // ---- Attendance ----
  Future<Map<String, dynamic>> attendanceSummary({String? date}) async =>
      _map(await api.get(ApiEndpoints.attendanceSummary,
          query: date == null ? null : {'date': date}));

  Future<List<Map<String, dynamic>>> attendanceList({String? date}) async {
    final rows = <Map<String, dynamic>>[];
    var page = 1;

    while (true) {
      final response = await api.get(ApiEndpoints.attendanceAdmin, query: {
        if (date != null) 'date': date,
        'page': page,
        'page_size': 100,
      });
      final data = _map(response);
      final results = data['results'];
      if (results is! List) {
        if (page == 1) return extractList(response);
        throw const FormatException(
            'Attendance pagination ended before all rows were returned.');
      }

      final pageRows = _pageRows(results, 'attendance');
      final count = _requiredPageInt(data['count'], 'attendance count');
      final responsePage = _requiredPageInt(data['page'], 'attendance page');
      if (responsePage != page || count < 0) {
        throw const FormatException(
            'The attendance pagination response is invalid.');
      }
      rows.addAll(pageRows);
      if (rows.length >= count) return rows;
      if (pageRows.isEmpty) {
        throw const FormatException(
            'Attendance pagination ended before all rows were returned.');
      }
      page++;
    }
  }

  Future<List<Map<String, dynamic>>> approvedLeaves() async {
    final rows = <Map<String, dynamic>>[];
    var page = 1;

    while (true) {
      final data = _map(await api.get(ApiEndpoints.leaveApprovals, query: {
        'status': 'APPROVED',
        'page': page,
        'page_size': 100,
      }));
      final results = data['results'];
      if (results is! List) {
        throw const FormatException(
            'The approved leave response has no results list.');
      }

      final pageRows = _pageRows(results, 'approved leave');
      final count = _requiredPageInt(data['count'], 'approved leave count');
      final responsePage =
          _requiredPageInt(data['page'], 'approved leave page');
      if (responsePage != page || count < 0) {
        throw const FormatException(
            'The approved leave pagination response is invalid.');
      }
      rows.addAll(pageRows);
      if (rows.length >= count) return rows;
      if (pageRows.isEmpty) {
        throw const FormatException(
            'Approved leave pagination ended before all rows were returned.');
      }
      page++;
    }
  }

  List<Map<String, dynamic>> _pageRows(List<dynamic> values, String name) {
    if (values.any((value) => value is! Map)) {
      throw FormatException('An $name result was not an object.');
    }
    return values
        .map((value) => Map<String, dynamic>.from(value as Map))
        .toList();
  }

  int _requiredPageInt(dynamic value, String field) {
    final result = value is int ? value : int.tryParse('$value');
    if (result == null) throw FormatException('Invalid $field value.');
    return result;
  }

  Future<List<Map<String, dynamic>>> employeeAttendance(int id) async =>
      extractList(await api.get(ApiEndpoints.attendanceOfEmployee(id)));

  Future<void> manualAttendance(Map<String, dynamic> body) =>
      api.post(ApiEndpoints.attendanceManual, data: body);

  // ---- Employees ----
  Future<List<Map<String, dynamic>>> employees() async =>
      extractList(await api.get(ApiEndpoints.employees));

  Future<Map<String, dynamic>> employee(int id) async =>
      _map(await api.get(ApiEndpoints.employee(id)));

  Future<void> updateEmployee(int id, Map<String, dynamic> body) =>
      api.patch(ApiEndpoints.employee(id), data: body);

  // ---- Generic list (branches, shifts, departments, designations) ----
  Future<List<Map<String, dynamic>>> list(String endpoint) async =>
      extractList(await api.get(endpoint));
}
