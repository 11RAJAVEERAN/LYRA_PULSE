import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../employee_management_routes.dart';
import '../models/attendance_day_model.dart';
import '../models/employee_model.dart';
import '../services/employee_management_api.dart';

class EmployeeInsightsController extends GetxController {
  EmployeeInsightsController(this._api);

  final EmployeeManagementApi _api;
  final isLoading = true.obs;
  final isRefreshing = false.obs;
  final errorMessage = ''.obs;
  final attendanceDays = <AttendanceDayModel>[].obs;
  final selectedMonth = DateTime(DateTime.now().year, DateTime.now().month).obs;
  final employee = Rxn<EmployeeModel>();
  final employeeDetails = <String, dynamic>{}.obs;
  final attendanceLog = Rxn<Map<String, dynamic>>();
  final selectedDate = Rxn<DateTime>();
  final selectedDayDetails = <String, dynamic>{}.obs;
  final isRegularizationLoading = false.obs;
  final isAttendanceActionBusy = false.obs;
  final attendanceActionError = ''.obs;
  final attendanceActionMessage = ''.obs;

  bool get canGoToNextMonth {
    final currentMonth = DateTime(DateTime.now().year, DateTime.now().month);
    return selectedMonth.value.isBefore(currentMonth);
  }

  AttendanceDayModel? get selectedAttendanceDay {
    final date = selectedDate.value;
    return date == null ? null : dayFor(date);
  }

  bool get canEditSelectedDate {
    final date = selectedDate.value;
    return attendanceLog.value?['can_edit'] == true &&
        selectedAttendanceDay?.editable == true &&
        date != null &&
        !DateTime(date.year, date.month, date.day).isAfter(DateTime(
            DateTime.now().year, DateTime.now().month, DateTime.now().day));
  }

  String get nextPunchAction {
    final sessions = selectedAttendanceDay?.sessions ?? const [];
    if (sessions.isEmpty || sessions.last['check_out_at'] != null) {
      return 'CHECK_IN';
    }
    return 'CHECK_OUT';
  }

  int? get selectedBranchId {
    final logBranch = attendanceLog.value?['branch_id'];
    final directId = int.tryParse('$logBranch');
    if (directId != null && directId > 0) return directId;
    final employeeBranch = employeeDetails['branch'];
    if (employeeBranch is Map) {
      final id = int.tryParse('${employeeBranch['id']}');
      if (id != null && id > 0) return id;
    }
    return null;
  }

  @override
  void onInit() {
    super.onInit();
    final arg = Get.arguments;
    if (arg is EmployeeModel) employee.value = arg;
    if (employee.value == null) {
      errorMessage.value = 'Employee details were not provided.';
      isLoading.value = false;
      return;
    }
    loadInsights();
  }

  Future<void> loadInsights() async {
    final current = employee.value;
    if (current == null || current.id <= 0) {
      errorMessage.value = 'A valid employee ID is required to load insights.';
      isLoading.value = false;
      return;
    }
    try {
      isLoading.value = true;
      errorMessage.value = '';
      final employeeResponse = await _api.getEmployee(current.id);
      employeeDetails.assignAll(_unwrapMap(employeeResponse));
      await _loadMonthAttendance();
    } catch (error) {
      errorMessage.value = _errorMessage(
        error,
        fallback: 'Unable to load insights. Please try again.',
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshAttendance() async {
    final current = employee.value;
    if (current == null || current.id <= 0) {
      errorMessage.value =
          'A valid employee ID is required to load attendance.';
      return;
    }
    try {
      isRefreshing.value = true;
      errorMessage.value = '';
      await _loadMonthAttendance();
      final date = selectedDate.value;
      if (date != null) await loadSelectedDate();
    } catch (error) {
      errorMessage.value = _errorMessage(
        error,
        fallback: 'Unable to refresh attendance. Please try again.',
      );
    } finally {
      isRefreshing.value = false;
    }
  }

  void previousMonth() {
    final d = selectedMonth.value;
    selectedMonth.value = DateTime(d.year, d.month - 1);
    attendanceDays.clear();
    _loadMonthAttendanceForNavigation();
  }

  void nextMonth() {
    if (!canGoToNextMonth) return;
    final d = selectedMonth.value;
    selectedMonth.value = DateTime(d.year, d.month + 1);
    attendanceDays.clear();
    _loadMonthAttendanceForNavigation();
  }

  Future<void> _loadMonthAttendanceForNavigation() async {
    try {
      isRefreshing.value = true;
      errorMessage.value = '';
      await _loadMonthAttendance();
    } catch (error) {
      errorMessage.value = _errorMessage(
        error,
        fallback: 'Unable to load this month’s attendance.',
      );
    } finally {
      isRefreshing.value = false;
    }
  }

  Future<void> _loadMonthAttendance() async {
    final current = employee.value;
    if (current == null || current.id <= 0) {
      throw const FormatException('A valid employee ID is required.');
    }
    final month = selectedMonth.value;
    final start = DateTime(month.year, month.month, 1);
    final lastDay = DateTime(month.year, month.month + 1, 0);
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    if (start.isAfter(todayDate)) {
      attendanceDays.clear();
      attendanceLog.value = null;
      return;
    }
    final end = lastDay.isAfter(todayDate) ? todayDate : lastDay;
    final response = await _api.getAttendanceLog(
      employeeId: current.id,
      startDate: _isoDate(start),
      endDate: _isoDate(end),
      selectedDate: _isoDate(end),
    );
    final data = _unwrapMap(response);
    final logEmployee = data['employee'];
    if (logEmployee is Map &&
        logEmployee['id'] != null &&
        int.tryParse('${logEmployee['id']}') != current.id) {
      throw const FormatException(
        'The attendance log belongs to a different employee.',
      );
    }
    final rawDays = data['dates'];
    if (rawDays is! List || rawDays.any((item) => item is! Map)) {
      throw const FormatException(
        'The attendance log did not contain valid date records.',
      );
    }
    final parsedDays = rawDays
        .map(
          (item) => AttendanceDayModel.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
    attendanceLog.value = data;
    attendanceDays.assignAll(parsedDays);
  }

  void openRegularization(DateTime date) {
    selectedDate.value = DateTime(date.year, date.month, date.day);
    selectedDayDetails.clear();
    attendanceActionError.value = '';
    attendanceActionMessage.value = '';
    isRegularizationLoading.value = true;
    Get.toNamed(EmployeeManagementRoutes.regularization);
    loadSelectedDate();
  }

  Future<void> loadSelectedDate() async {
    final current = employee.value;
    final date = selectedDate.value;
    if (current == null || date == null || current.id <= 0) {
      attendanceActionError.value =
          'A selected employee and date are required.';
      isRegularizationLoading.value = false;
      return;
    }
    if (DateTime(date.year, date.month, date.day).isAfter(DateTime(
        DateTime.now().year, DateTime.now().month, DateTime.now().day))) {
      selectedDayDetails.clear();
      isRegularizationLoading.value = false;
      return;
    }
    try {
      isRegularizationLoading.value = true;
      attendanceActionError.value = '';
      final response = await _api.getAttendance(
        current.id,
        date: _isoDate(date),
      );
      final details = _unwrapMap(response);
      _ensureEmployeeMatches(details, current.id);
      selectedDayDetails.assignAll(details);
    } catch (error) {
      attendanceActionError.value = _errorMessage(
        error,
        fallback: 'Unable to load this date’s attendance.',
      );
    } finally {
      isRegularizationLoading.value = false;
    }
  }

  Future<void> selectRegularizationDate(DateTime date) async {
    final selected = DateTime(date.year, date.month, date.day);
    selectedDate.value = selected;
    selectedMonth.value = DateTime(selected.year, selected.month);
    attendanceActionError.value = '';
    attendanceActionMessage.value = '';
    await refreshAttendance();
  }

  Future<bool> applyAttendanceAction(String code) async {
    const supportedCodes = {'FD', 'HD', 'A'};
    if (!supportedCodes.contains(code)) {
      attendanceActionError.value = 'This attendance action is unavailable.';
      return false;
    }
    if (!canEditSelectedDate) {
      attendanceActionError.value =
          'You do not have permission to change attendance for this date.';
      return false;
    }
    final current = employee.value;
    final date = selectedDate.value;
    if (current == null || date == null) return false;
    isAttendanceActionBusy.value = true;
    attendanceActionError.value = '';
    attendanceActionMessage.value = '';
    try {
      await _api.applyAttendanceAdjustment(
        employeeId: current.id,
        attendanceDate: _isoDate(date),
        code: code,
        reason: 'Regularization from mobile attendance insights',
      );
      attendanceActionMessage.value = 'Attendance classification updated.';
      await _refreshAfterAttendanceChange();
      return true;
    } catch (error) {
      attendanceActionError.value = _errorMessage(
        error,
        fallback: 'Unable to update attendance classification.',
      );
      return false;
    } finally {
      isAttendanceActionBusy.value = false;
    }
  }

  Future<bool> addAttendancePunch(TimeOfDay time) async {
    if (!canEditSelectedDate) {
      attendanceActionError.value =
          'You do not have permission to add a punch for this date.';
      return false;
    }
    final current = employee.value;
    final date = selectedDate.value;
    final branchId = selectedBranchId;
    if (current == null || date == null) return false;
    if (branchId == null) {
      attendanceActionError.value =
          'The employee’s branch was not returned by the attendance API.';
      return false;
    }
    final now = DateTime.now();
    final punchDateTime =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (punchDateTime.isAfter(now)) {
      attendanceActionError.value = 'A future punch time cannot be saved.';
      return false;
    }
    isAttendanceActionBusy.value = true;
    attendanceActionError.value = '';
    attendanceActionMessage.value = '';
    try {
      await _api.addAttendancePunch(
        employeeId: current.id,
        branchId: branchId,
        attendanceDate: _isoDate(date),
        action: nextPunchAction,
        time:
            '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
        reason: 'Added from mobile attendance insights',
      );
      attendanceActionMessage.value =
          '${nextPunchAction == 'CHECK_IN' ? 'Punch in' : 'Punch out'} added.';
      await _refreshAfterAttendanceChange();
      return true;
    } catch (error) {
      attendanceActionError.value = _errorMessage(
        error,
        fallback: 'Unable to add this attendance punch.',
      );
      return false;
    } finally {
      isAttendanceActionBusy.value = false;
    }
  }

  Future<void> _refreshAfterAttendanceChange() async {
    try {
      await _loadMonthAttendance();
      await loadSelectedDate();
    } catch (error) {
      attendanceActionError.value =
          'Saved successfully, but attendance could not refresh: '
          '${_errorMessage(error, fallback: 'Please refresh manually.')}';
    }
  }

  AttendanceDayModel? dayFor(DateTime date) {
    for (final item in attendanceDays) {
      if (item.date.year == date.year &&
          item.date.month == date.month &&
          item.date.day == date.day) {
        return item;
      }
    }
    return null;
  }

  List<AttendanceDayModel> get selectedMonthDays => attendanceDays
      .where(
        (item) =>
            item.date.year == selectedMonth.value.year &&
            item.date.month == selectedMonth.value.month,
      )
      .toList();

  Map<String, int> get selectedMonthStatusCounts {
    final counts = <String, int>{};
    final categoriesByDate = <DateTime, String>{};
    for (final item in selectedMonthDays) {
      final statusCategoryValue = statusCategory(item.status);
      if (statusCategoryValue != null) {
        final category = switch (statusCategoryValue) {
          'late' => 'present',
          'sandwich_leave' => 'leave',
          _ => statusCategoryValue,
        };
        final date = DateTime(item.date.year, item.date.month, item.date.day);
        categoriesByDate.putIfAbsent(date, () => category);
      }
    }
    for (final category in categoriesByDate.values) {
      counts.update(category, (value) => value + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  String get employeeName =>
      _employeeDetail(['full_name', 'name', 'employee_name', 'user_name']) ??
      employee.value?.name ??
      'Employee';

  String get employeeCode =>
      _employeeDetail(['employee_code', 'emp_code', 'code', 'employee_id']) ??
      employee.value?.employeeCode ??
      '';

  String? _employeeDetail(List<String> keys) {
    for (final source in [
      employeeDetails,
      if (employeeDetails['employee'] is Map)
        Map<String, dynamic>.from(employeeDetails['employee'] as Map),
    ]) {
      for (final key in keys) {
        final value = source[key];
        if (value != null && '$value'.trim().isNotEmpty) {
          return '$value';
        }
      }
    }
    return null;
  }

  static String? statusCategory(String status) {
    final value = status.toLowerCase().replaceAll('_', ' ').trim();
    if (value == 'wo' ||
        value.contains('week off') ||
        value.contains('weekoff')) {
      return 'week_off';
    }
    if (value.contains('holiday')) {
      return 'holiday';
    }
    if (value.contains('sandwich leave')) {
      return 'sandwich_leave';
    }
    if (value == 'hd' || value.contains('half day')) {
      return 'half_day';
    }
    if (value.contains('leave') || value.contains('time off')) {
      return 'leave';
    }
    if (value == 'a' || value.contains('absent')) {
      return 'absent';
    }
    if (value.contains('punch error')) {
      return 'punch_error';
    }
    if (value.contains('late')) {
      return 'late';
    }
    if (value == 'fd' ||
        value.contains('full day') ||
        value.contains('present')) {
      return 'present';
    }
    return null;
  }

  Future<void> openMoreDetail(String key) async {
    final id = employee.value?.id;
    if (id == null) {
      return;
    }
    try {
      if (key == 'shift') {
        await _api.getShiftHistory(id);
        Get.snackbar('Manage Shift', 'Shift history loaded.');
      } else if (key == 'documents') {
        await _api.getDocuments(id);
        Get.snackbar('Document Library', 'Employee documents loaded.');
      } else if (key == 'basic') {
        Get.dialog(GetAlertDialog(details: employeeDetails));
      } else {
        Get.snackbar(key, 'இந்த feature-க்கு API route வழங்கப்படவில்லை.');
      }
    } catch (_) {
      Get.snackbar(key, 'Unable to load this information.');
    }
  }

  static Map<String, dynamic> _unwrapMap(dynamic raw) {
    if (raw is Map) {
      final value = raw['data'] ?? raw;
      if (value is Map) return Map<String, dynamic>.from(value);
    }
    throw const FormatException(
        'The attendance API response was not an object.');
  }

  static void _ensureEmployeeMatches(
    Map<String, dynamic> record,
    int expectedEmployeeId,
  ) {
    dynamic id = record['employee_id'];
    final employeeValue = record['employee'];
    if (employeeValue is Map) {
      id ??= employeeValue['id'] ?? employeeValue['pk'];
    } else {
      id ??= employeeValue;
    }
    if (id == null) return;
    final parsedId = int.tryParse('$id');
    if (parsedId != null && parsedId != expectedEmployeeId) {
      throw const FormatException(
        'The attendance response contained a different employee.',
      );
    }
  }

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static String _errorMessage(
    Object error, {
    required String fallback,
  }) {
    if (error is FormatException) return error.message;
    if (error is DioException) {
      final response = error.response?.data;
      if (response is Map) {
        final message = response['message'] ?? response['detail'];
        if (message != null && '$message'.trim().isNotEmpty) return '$message';
        final nested = response['data'];
        final errors = response['errors'] ??
            (nested is Map ? nested['errors'] ?? nested : null) ??
            response;
        if (errors is Map) {
          final messages = errors.entries
              .where((entry) => entry.key != 'success')
              .map((entry) {
                final value = entry.value;
                return value is List
                    ? value.map((item) => '$item').join(' ')
                    : '$value';
              })
              .where((value) => value.trim().isNotEmpty)
              .toList();
          if (messages.isNotEmpty) return messages.join(' ');
        }
      }
      if (error.message?.trim().isNotEmpty == true) return error.message!;
    }
    return fallback;
  }
}

class GetAlertDialog extends StatelessWidget {
  const GetAlertDialog({super.key, required this.details});

  final Map<String, dynamic> details;

  @override
  Widget build(BuildContext context) {
    final entries = details.entries
        .where((e) => e.value != null && e.value.toString().trim().isNotEmpty)
        .take(12)
        .toList();
    return AlertDialog(
      title: const Text('Basic Details'),
      content: SizedBox(
        width: double.maxFinite,
        child: entries.isEmpty
            ? const Text('Employee details are not available in the response.')
            : ListView(
                shrinkWrap: true,
                children: entries
                    .map((e) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child:
                              Text('${e.key.replaceAll('_', ' ')}: ${e.value}'),
                        ))
                    .toList(),
              ),
      ),
      actions: [
        TextButton(onPressed: () => Get.back(), child: const Text('Close')),
      ],
    );
  }
}
