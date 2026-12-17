import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';

const _inKeys = ['check_in', 'check_in_time', 'in_time'];
const _outKeys = ['check_out', 'check_out_time', 'out_time'];

String statusOf(Map<String, dynamic> e) =>
    '${pick(e, ['status', 'attendance_status'], '')}'.toLowerCase();

Map<String, dynamic>? _lastSession(Map<String, dynamic> e) {
  final sessions = e['sessions'];
  if (sessions is! List) return null;
  for (final session in sessions.reversed) {
    if (session is Map) return Map<String, dynamic>.from(session);
  }
  return null;
}

bool attendanceHasCheckIn(Map<String, dynamic> e) {
  final status = statusOf(e);
  final state = '${e['state'] ?? ''}'.toUpperCase();
  final session = _lastSession(e);
  return e['has_check_in'] == true ||
      pick(e, [..._inKeys, 'check_in_at']) != null ||
      (session != null &&
          pick(session, ['check_in_at', 'check_in', 'in_time']) != null) ||
      status == 'present' ||
      status == 'late' ||
      status == 'checked in' ||
      status == 'checked_in' ||
      state == 'CHECKED_IN' ||
      state == 'ON_BREAK' ||
      state == 'CHECKED_OUT';
}

String attendanceStateLabel(Map<String, dynamic> e) {
  final state = '${e['state'] ?? ''}'.toUpperCase();
  if (state == 'CHECKED_IN') return 'Working';
  if (state == 'ON_BREAK' || state == 'CHECKED_OUT') return 'On Break';

  final session = _lastSession(e);
  final checkIn = session == null
      ? pick(e, [..._inKeys, 'check_in_at'])
      : pick(session, ['check_in_at', 'check_in', 'in_time']);
  final checkOut = session == null
      ? pick(e, [..._outKeys, 'check_out_at'])
      : pick(session, ['check_out_at', 'check_out', 'out_time']);
  if (checkIn == null) return 'Not in Yet';
  return checkOut == null ? 'Working' : 'On Break';
}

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
  final approvedLeaveRequests = <Map<String, dynamic>>[].obs;
  final shifts = <Map<String, dynamic>>[].obs;
  final selectedShift = Rxn<Map<String, dynamic>>();
  final tab = 0.obs; // 0 Checked In, 1 Not in Yet, 2 Time Off
  final search = ''.obs;
  final showAllEmployees = false.obs;
  final Map<String, Set<String>> _shiftByEmp = {};
  bool _supportingDataLoaded = false;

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
    final leaveF = _safe(_repo.approvedLeaves());
    final shiftF = _safe(_repo.list(ApiEndpoints.shifts));
    final asgF = _safe(_repo.list(ApiEndpoints.shiftAssignments));
    final att = await attF;
    final emp = await empF;
    final leave = await leaveF;
    final sh = await shiftF;
    final asg = await asgF;

    if (att == null || leave == null) {
      error.value =
          'Failed to load dashboard attendance or leave data. Please check your internet connection or server.';
    } else {
      _supportingDataLoaded = true;
      error.value = null;
    }
    if (att != null) attendance.assignAll(att);
    if (emp != null) employees.assignAll(emp);
    if (leave != null) approvedLeaveRequests.assignAll(leave);
    if (sh != null) shifts.assignAll(sh);
    if (asg != null) _buildShiftMap(asg);
    loading.value = false;
  }

  /// Attendance mark panna apram (or back vandha apram) idhai call pannunga.
  Future<void> refreshAttendance() async {
    final day = DateFormat('yyyy-MM-dd').format(date.value);
    try {
      attendance.assignAll(await _repo.attendanceList(date: day));
      if (_supportingDataLoaded) error.value = null;
    } catch (_) {
      error.value =
          'Failed to refresh attendance. Please check your internet connection or server.';
    }
  }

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
    if (_same(date.value, n.subtract(const Duration(days: 1)))) {
      return 'Yesterday';
    }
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
  bool _hasIn(Map<String, dynamic> e) => attendanceHasCheckIn(e);

  bool _isOff(Map<String, dynamic> e) {
    final values = [
      for (final key in [
        'status',
        'attendance_status',
        'classification',
        'classification_display',
      ])
        '${e[key] ?? ''}'.toLowerCase(),
    ];
    return values.any((value) =>
        value.contains('leave') ||
        value.contains('time off') ||
        value.contains('holiday'));
  }

  String get _selectedDay => DateFormat('yyyy-MM-dd').format(date.value);

  String _latestCheckIn(Map<String, dynamic> row) {
    final session = _lastSession(row);
    final value = session == null
        ? pick(row, [..._inKeys, 'check_in_at'])
        : pick(session, ['check_in_at', 'check_in', 'in_time']);
    return value?.toString() ?? '';
  }

  List<Map<String, dynamic>> get _att {
    final byEmployeeAndDay = <String, Map<String, dynamic>>{};
    for (final row in attendance) {
      final rowDate = row['attendance_date']?.toString();
      if (rowDate != null && rowDate != _selectedDay) continue;
      final employeeId = rowEmployeeId(row);
      if (employeeId == null) continue;
      final key = '$employeeId|${rowDate ?? _selectedDay}';
      final existing = byEmployeeAndDay[key];
      if (existing == null ||
          (!_hasIn(existing) && _hasIn(row)) ||
          _latestCheckIn(row).compareTo(_latestCheckIn(existing)) > 0) {
        byEmployeeAndDay[key] = row;
      }
    }
    return byEmployeeAndDay.values
        .where((e) => _shiftOk(e, att: true))
        .toList();
  }

  List<Map<String, dynamic>> get checkedIn =>
      _att.where((e) => _hasIn(e) && !_isOff(e)).toList();

  List<Map<String, dynamic>> get timeOff {
    final result = <String, Map<String, dynamic>>{};
    final checkedInIds =
        checkedIn.map(rowEmployeeId).whereType<String>().toSet();
    final checkedInCodes = checkedIn
        .map(empCode)
        .where((code) => code.isNotEmpty)
        .map((code) => code.toUpperCase())
        .toSet();

    for (final row in _att.where(_isOff)) {
      final id = rowEmployeeId(row);
      if (id != null && checkedInIds.contains(id)) continue;
      final code = empCode(row);
      if (code.isNotEmpty && checkedInCodes.contains(code.toUpperCase())) {
        continue;
      }
      result['${id ?? code}|$_selectedDay'] = row;
    }

    final employeesByCode = <String, Map<String, dynamic>>{
      for (final row in [...employees, ..._att])
        if (empCode(row).isNotEmpty)
          empCode(row).toUpperCase(): _nested(row) ?? row,
    };
    for (final leave in approvedLeaveRequests) {
      if ('${leave['status'] ?? ''}'.toUpperCase() != 'APPROVED') continue;
      final start = leave['start_date']?.toString();
      final end = leave['end_date']?.toString();
      if (start == null ||
          end == null ||
          start.compareTo(_selectedDay) > 0 ||
          end.compareTo(_selectedDay) < 0) {
        continue;
      }

      final code = '${leave['employee_code'] ?? ''}';
      final employee = employeesByCode[code.toUpperCase()];
      final rawId = employee?['id'];
      final id = rawId == null ? null : '$rawId';
      if ((id != null && checkedInIds.contains(id)) ||
          (code.isNotEmpty && checkedInCodes.contains(code.toUpperCase()))) {
        continue;
      }
      final row = <String, dynamic>{
        'employee': employee ??
            {
              'name': leave['employee_name'],
              'employee_code': code,
            },
        'employee_code': code,
        'employee_name': leave['employee_name'],
        'attendance_date': _selectedDay,
        'status': 'Time Off',
        'leave_type': leave['leave_type'],
      };
      result['${id ?? code}|$_selectedDay'] = row;
    }

    return result.values.toList();
  }

  List<Map<String, dynamic>> get working =>
      checkedIn.where((e) => attendanceStateLabel(e) == 'Working').toList();

  int get onBreakCount =>
      checkedIn.where((e) => attendanceStateLabel(e) == 'On Break').length;

  String attendanceStatus(Map<String, dynamic> e) => attendanceStateLabel(e);

  List<Map<String, dynamic>> get notInYet {
    final timeOffIds = timeOff.map(rowEmployeeId).whereType<String>().toSet();
    final timeOffCodes = timeOff
        .map(empCode)
        .where((code) => code.isNotEmpty)
        .map((code) => code.toUpperCase())
        .toSet();
    return _att.where((e) {
      if (_hasIn(e) || _isOff(e) || !_shiftOk(e, att: true)) return false;
      final id = rowEmployeeId(e);
      if (id != null && timeOffIds.contains(id)) return false;
      final code = empCode(e);
      return code.isEmpty || !timeOffCodes.contains(code.toUpperCase());
    }).toList();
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
    return DateTime(
        day.year, day.month, day.day, int.parse(m[1]!), int.parse(m[2]!));
  }

  /// "2h 52m" - check-out irundha adhuvarai, illana ippo varai (indhaiku mattum).
  String workedFor(Map<String, dynamic> e) {
    final sessions = e['sessions'];
    if (sessions is List && sessions.isNotEmpty) {
      var total = Duration.zero;
      var foundStart = false;
      for (var index = 0; index < sessions.length; index++) {
        final value = sessions[index];
        if (value is! Map) continue;
        final session = Map<String, dynamic>.from(value);
        final start = _dt(pick(session, ['check_in_at', 'check_in']));
        if (start == null) continue;
        foundStart = true;
        final outRaw = pick(session, ['check_out_at', 'check_out']);
        final end = outRaw != null
            ? _dt(outRaw)
            : (index == sessions.length - 1 &&
                    isToday &&
                    attendanceStateLabel(e) == 'Working'
                ? DateTime.now()
                : null);
        if (end != null && !end.isBefore(start)) {
          total += end.difference(start);
        }
      }
      if (foundStart) return _formatDuration(total);
    }

    final seconds = e['working_seconds'];
    if (seconds is num && seconds >= 0) {
      return _formatDuration(Duration(seconds: seconds.toInt()));
    }
    final start = _dt(pick(e, [..._inKeys, 'check_in_at']));
    if (start == null) return '';
    final outRaw = pick(e, [..._outKeys, 'check_out_at']);
    final end = outRaw != null
        ? _dt(outRaw)
        : (isToday && attendanceStateLabel(e) == 'Working'
            ? DateTime.now()
            : null);
    if (end == null || end.isBefore(start)) return '';
    return _formatDuration(end.difference(start));
  }

  String _formatDuration(Duration duration) =>
      '${duration.inHours}h ${duration.inMinutes % 60}m';

  bool isLate(Map<String, dynamic> e) =>
      statusOf(e).contains('late') || e['is_late'] == true;
}
