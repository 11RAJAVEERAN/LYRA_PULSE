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
  Future<Map<String, dynamic>> sendOtp(String identifier) async => _flat(
      await api.post('/api/v1/auth/admin/send-otp/',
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

  Future<List<Map<String, dynamic>>> attendanceList({String? date}) async =>
      extractList(await api.get(ApiEndpoints.attendanceAdmin,
          query: date == null ? null : {'date': date}));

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
