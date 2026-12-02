import 'package:dio/dio.dart';

import '../../../data/providers/api_provider.dart';
import '../models/leave_model.dart';

class LeaveService {
  LeaveService(this._api);
  final ApiProvider _api;

  dynamic _data(Response<dynamic> response) =>
      (response.data as Map<String, dynamic>)['data'] ?? response.data;

  Future<List<LeaveModel>> getLeaves() async {
    final data = _data(await _api.getMyLeaves());
    if (data is! List) return const [];
    return data.whereType<Map<String, dynamic>>().map(LeaveModel.fromJson).toList();
  }

  Future<void> applyLeave({
    required String leaveType,
    required DateTime startDate,
    required DateTime endDate,
    required String duration,
    required String reason,
  }) async {
    await _api.applyLeave({
      'leave_type': leaveType,
      'start_date': _date(startDate),
      'end_date': _date(endDate),
      'duration': duration == 'Half Day' ? 'HALF_DAY' : 'FULL_DAY',
      'reason': reason,
    });
  }

  Future<void> withdrawLeave(String id) async {
    await _api.withdrawLeave(id);
  }

  String _date(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
