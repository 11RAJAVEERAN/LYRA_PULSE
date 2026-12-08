import '../../core/constants/api_endpoints.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/token_storage.dart';
import '../../core/utils/helpers.dart';

/// Ella admin API call-um inga. Pinnadi grow aana split pannikalam.
class AdminRepository {
  final ApiClient api;
  final TokenStorage tokens;
  AdminRepository(this.api, this.tokens);

  Map<String, dynamic> _map(dynamic d) =>
      Map<String, dynamic>.from(d is Map && d['data'] is Map ? d['data'] : d);

  // ---- Auth ----
  // NOTE: backend body key 'phone' nu assume pannirukken. 'email' na inga maathunga.
  Future<void> sendOtp(String phone) =>
    api.post(ApiEndpoints.adminSendOtp, data: {'identifier': phone});

Future<void> verifyOtp(String phone, String otp) async {
  final m = _map(await api.post(ApiEndpoints.adminVerifyOtp,
      data: {'identifier': phone, 'otp': otp}));
  await tokens.save(m['access'], m['refresh']);
}

  Future<Map<String, dynamic>> me() async => _map(await api.get(ApiEndpoints.me));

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

  Future<List<Map<String, dynamic>>> attendanceList({String? date, String? search}) async {
    final q = <String, dynamic>{};
    if (date != null) q['date'] = date;
    if (search != null && search.isNotEmpty) q['search'] = search;
    return extractList(await api.get(ApiEndpoints.attendanceAdmin, query: q));
  }

  Future<void> manualAttendance(Map<String, dynamic> body) =>
      api.post(ApiEndpoints.attendanceManual, data: body);

  // ---- Employees ----
  Future<List<Map<String, dynamic>>> employees({String? search}) async =>
      extractList(await api.get(ApiEndpoints.employees,
          query: (search == null || search.isEmpty) ? null : {'search': search}));

  Future<Map<String, dynamic>> employee(int id) async =>
      _map(await api.get(ApiEndpoints.employee(id)));

  Future<void> updateEmployee(int id, Map<String, dynamic> body) =>
      api.patch(ApiEndpoints.employee(id), data: body);

  // ---- Generic masters (branches, shifts, departments, designations) ----
  Future<List<Map<String, dynamic>>> list(String endpoint) async =>
      extractList(await api.get(endpoint));
}
