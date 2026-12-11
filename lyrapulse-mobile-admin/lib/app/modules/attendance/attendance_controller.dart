import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/base/base_list_controller.dart';
import '../../core/utils/helpers.dart';

class AttendanceController extends BaseListController {
  final date = DateTime.now().obs;
  final statusFilter = 'All'.obs;
  static const filters = ['All', 'Present', 'Absent', 'Late'];

  String get dateStr => DateFormat('yyyy-MM-dd').format(date.value);

  bool get isToday {
    final n = DateTime.now();
    final d = date.value;
    return d.year == n.year && d.month == n.month && d.day == n.day;
  }

  @override
  Future<List<Map<String, dynamic>>> fetch() =>
      repo.attendanceList(date: dateStr);

  @override
  bool filter(Map<String, dynamic> e) {
    final f = statusFilter.value;
    if (f == 'All') return true;
    final s = '${pick(e, ['status', 'attendance_status'], '')}'.toLowerCase();
    return s.contains(f.toLowerCase());
  }

  void setDate(DateTime d) {
    date.value = d;
    load();
  }

  void shiftDay(int days) {
    final n = date.value.add(Duration(days: days));
    if (n.isAfter(DateTime.now())) return;
    setDate(n);
  }
}
