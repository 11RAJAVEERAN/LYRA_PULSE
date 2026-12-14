import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';

const _inKeys = ['check_in', 'check_in_time', 'in_time'];
const _outKeys = ['check_out', 'check_out_time', 'out_time'];

String statusOf(Map<String, dynamic> e) =>
    '${pick(e, ['status', 'attendance_status'], '')}'.toLowerCase();

Map<String, dynamic>? _nested(Map<String, dynamic> e) {
  final x = e['employee'];
  return x is Map ? Map<String, dynamic>.from(x) : null;
}

/// Attendance / assignment row-la irundhu employee id edukkum.
String? rowEmployeeId(Map<String, dynamic> e) {
  final n = _nested(e);
  if (n != null && n['id'] != null) return '${n['id']}';
  final x = e['employee'];
  if (x != null && x is! Map) return '$x';
  final id = e['employee_id'];
  return id == null ? null : '$id';
}

String empCode(Map<String, dynamic> e) {
  const keys = ['employee_code', 'emp_code', 'code', 'employee_id'];
  final n = _nested(e);
  final v = pick(e, keys) ?? (n == null ? null : pick(n, keys));
  return v == null ? '' : '$v';
}

Set<String> _tokens(dynamic v) {
  if (v == null) return {};
  if (v is Map) {
    return {
      for (final k in ['id', 'name', 'title', 'code'])
        if (v[k] != null) '${v[k]}'.toLowerCase()
    };
  }
  return {'$v'.toLowerCase()};
}

class HomeController extends GetxController {
  final _repo = Get.find<AdminRepository>();

  final loading = true.obs;
  final error = RxnString();
  final date = DateTime.now().obs;
  final attendance = <Map<String, dynamic>>[].obs;
  final employees = <Map<String, dynamic>>[].obs;
  final shifts = <Map<String, dynamic>>[].obs;
  final selectedShift = Rxn<Map<String, dynamic>>();
  final tab = 0.obs; // 0 Checked In, 1 Not in Yet, 2 Time Off
  final search = ''.obs;
  final showAllEmployees = false.obs;
  final Map<String, Set<String>> _shiftByEmp = {};

  static const tabTitles = ['Checked In', 'Not in Yet', 'Time Off'];

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<T?> _safe<T>(Future<T> f) async {
    try {
      return await f;
    } catch (_) {
      return null;
    }
  }

  /// silent = true na full screen spinner kaattaama background la refresh aagum.
  Future<void> load({bool silent = false}) async {
    if (!silent) loading.value = true;
    error.value = null;
    final day = DateFormat('yyyy-MM-dd').format(date.value);

    final attF = _safe(_repo.attendanceList(date: day));
    final empF = _safe(_repo.employees());
    final shiftF = _safe(_repo.list(ApiEndpoints.shifts));
    final asgF = _safe(_repo.list(ApiEndpoints.shiftAssignments));
    final att = await attF;
    final emp = await empF;
    final sh = await shiftF;
    final asg = await asgF;

   if (att == null && emp == null) {
  error.value = 'Failed to load data. Please check your internet connection or server.';
}
    if (att != null) attendance.assignAll(att);
    if (emp != null) employees.assignAll(emp);
    if (sh != null) shifts.assignAll(sh);
    if (asg != null) _buildShiftMap(asg);
    loading.value = false;
  }

  /// Attendance mark panna apram (or back vandha apram) idhai call pannunga.
  Future<void> refreshAttendance() => load(silent: true);

  void _buildShiftMap(List<Map<String, dynamic>> rows) {
    _shiftByEmp.clear();
    for (final r in rows) {
      final id = rowEmployeeId(r);
      if (id == null) continue;
      _shiftByEmp
          .putIfAbsent(id, () => {})
          .addAll(_tokens(r['shift']).union(_tokens(r['shift_id'])));
    }
  }

  // ---------- date ----------
  bool _same(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool get isToday => _same(date.value, DateTime.now());

  String get dateLabel {
    final n = DateTime.now();
    if (_same(date.value, n)) return 'Today';
    if (_same(date.value, n.subtract(const Duration(days: 1)))) return 'Yesterday';
    return DateFormat('dd MMM').format(date.value);
  }

  String get headerDate => isToday
      ? 'Today · ${DateFormat('dd MMM').format(date.value)}'
      : DateFormat('EEE · dd MMM').format(date.value);

  void setDate(DateTime d) {
    date.value = d;
    showAllEmployees.value = false;
    load();
  }

  // ---------- shift filter ----------
  String get shiftLabel =>
      selectedShift.value == null ? 'All Shifts' : textOf(selectedShift.value);

  void setShift(Map<String, dynamic>? s) {
    selectedShift.value = s;
    showAllEmployees.value = false;
  }

  void setTab(int index) {
    tab.value = index;
    showAllEmployees.value = false;
  }

  void setSearch(String value) {
    search.value = value;
    showAllEmployees.value = false;
  }

  void toggleEmployeeList() => showAllEmployees.toggle();

  Set<String> _shiftTokens(Map<String, dynamic> e, bool isAttendanceRow) {
    final out = <String>{};
    final n = _nested(e);
    for (final src in [e, if (n != null) n]) {
      for (final k in ['shift', 'shift_name', 'shift_id', 'current_shift']) {
        out.addAll(_tokens(src[k]));
      }
    }
    final id = isAttendanceRow ? rowEmployeeId(e) : '${e['id']}';
    if (id != null) out.addAll(_shiftByEmp[id] ?? const <String>{});
    return out;
  }

  bool _shiftOk(Map<String, dynamic> e, {required bool att}) {
    final s = selectedShift.value;
    if (s == null) return true;
    return _shiftTokens(e, att).intersection(_tokens(s)).isNotEmpty;
  }

  // ---------- derived lists ----------
bool _hasIn(Map<String, dynamic> e) {
  final status = statusOf(e);

  return pick(e, _inKeys) != null ||
      status == 'present' ||
      status == 'late' ||
      status == 'checked in' ||
      status == 'checked_in';
}
  bool _isOff(Map<String, dynamic> e) {
    final s = statusOf(e);
    return s.contains('leave') || s.contains('time off') || s.contains('holiday');
  }

  List<Map<String, dynamic>> get _att =>
      attendance.where((e) => _shiftOk(e, att: true)).toList();

  List<Map<String, dynamic>> get checkedIn =>
      _att.where((e) => _hasIn(e) && !_isOff(e)).toList();

  List<Map<String, dynamic>> get timeOff => _att.where(_isOff).toList();

  List<Map<String, dynamic>> get working =>
      checkedIn.where((e) => pick(e, _outKeys) == null).toList();

  int get onBreakCount => _att.where((e) => statusOf(e).contains('break')).length;

  List<Map<String, dynamic>> get notInYet {
    if (employees.isEmpty) {
      return _att.where((e) => !_hasIn(e) && !_isOff(e)).toList();
    }
    final seen = <String>{};
    for (final e in [...checkedIn, ...timeOff]) {
      final id = rowEmployeeId(e);
      if (id != null) seen.add(id);
    }
    return employees
        .where((e) =>
            e['is_active'] != false &&
            _shiftOk(e, att: false) &&
            !seen.contains('${e['id']}'))
        .toList();
  }

  List<Map<String, dynamic>> get shown {
    final base = tab.value == 0
        ? checkedIn
        : tab.value == 1
            ? notInYet
            : timeOff;
    final q = search.value.trim().toLowerCase();
    if (q.isEmpty) return base;
    return base
        .where((e) =>
            personName(e).toLowerCase().contains(q) ||
            empCode(e).toLowerCase().contains(q))
        .toList();
  }

  List<Map<String, dynamic>> get visibleEmployees {
    final list = shown;
    return showAllEmployees.value ? list : list.take(5).toList();
  }

  // ---------- per-row helpers ----------
  DateTime? _dt(dynamic v) {
    if (v == null) return null;
    final s = '$v';
    final d = DateTime.tryParse(s);
    if (d != null) return d.toLocal();
    final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(s);
    if (m == null) return null;
    final day = date.value;
    return DateTime(day.year, day.month, day.day, int.parse(m[1]!), int.parse(m[2]!));
  }

  /// "2h 52m" - check-out irundha adhuvarai, illana ippo varai (indhaiku mattum).
  String workedFor(Map<String, dynamic> e) {
    final start = _dt(pick(e, _inKeys));
    if (start == null) return '';
    final outRaw = pick(e, _outKeys);
    final end = outRaw != null ? _dt(outRaw) : (isToday ? DateTime.now() : null);
    if (end == null || end.isBefore(start)) return '';
    final d = end.difference(start);
    return '${d.inHours}h ${d.inMinutes % 60}m';
  }

  bool isLate(Map<String, dynamic> e) =>
      statusOf(e).contains('late') || e['is_late'] == true;
}
