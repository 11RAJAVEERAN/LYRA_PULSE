import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../employee_management_routes.dart';
import '../models/attendance_day_model.dart';
import '../models/employee_model.dart';
import '../services/employee_management_api.dart';

class EmployeeInsightsController extends GetxController {
  EmployeeInsightsController(
    this._api, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final EmployeeManagementApi _api;
  final DateTime Function() _clock;
  final isLoading = true.obs;
  final isRefreshing = false.obs;
  final errorMessage = ''.obs;
  final attendanceDays = <AttendanceDayModel>[].obs;
  final approvedLeaveDates = <DateTime>{}.obs;
  final holidayDates = <DateTime>{}.obs;
  final shiftAssignments = <Map<String, dynamic>>[].obs;
  final shiftDetails = <int, Map<String, dynamic>>{}.obs;
  final selectedMonth = DateTime(DateTime.now().year, DateTime.now().month).obs;
  final employee = Rxn<EmployeeModel>();
  final employeeDetails = <String, dynamic>{}.obs;
  final attendanceLog = Rxn<Map<String, dynamic>>();
  final selectedDate = Rxn<DateTime>();
  final selectedDayDetails = <String, dynamic>{}.obs;
  final selectedFullDaySchedule = Rxn<_ScheduledFullDayHours>();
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

  bool get isSelectedFullDayRegularized =>
      isFullDayRegularized(selectedAttendanceDay);

  bool get hasSelectedAttendanceAdjustment =>
      selectedAttendanceDay?.raw['adjusted'] == true;

  bool isFullDayRegularized(AttendanceDayModel? day) {
    if (day?.raw['adjusted'] != true) return false;
    final classification =
        day?.raw['classification'] ?? day?.raw['classification_display'];
    return statusCategory('$classification') == 'present';
  }

  int? assignedShiftDurationSecondsFor(DateTime date) =>
      _workdayForDate(date)?.requiredSeconds;

  int? get selectedFullDayWorkingSeconds =>
      selectedAttendanceDay?.creditedWorkingSeconds ?? 8 * 60 * 60;

  int? get selectedFullDayBreakSeconds =>
      selectedFullDaySchedule.value?.breakSeconds;

  String get nextPunchAction {
    final sessions = selectedAttendanceDay?.sessions ?? const [];
    if (sessions.isEmpty || sessions.last['check_out_at'] != null) {
      return 'CHECK_IN';
    }
    return 'CHECK_OUT';
  }

  int? get selectedBranchId {
    final logBranch = attendanceLog.value?['branch_id'];
    return _positiveId(logBranch) ?? _positiveId(employeeDetails['branch']);
  }

  int? get _employeeOrganizationId {
    final branch = employeeDetails['branch'];
    final branchOrganization = branch is Map
        ? branch['organization_id'] ?? branch['organization']
        : null;
    return _positiveId(employeeDetails['organization']) ??
        _positiveId(branchOrganization);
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
      await _loadShiftSchedules(current.id);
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
      await _loadShiftSchedules(current.id);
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
    approvedLeaveDates.clear();
    holidayDates.clear();
    _loadMonthAttendanceForNavigation();
  }

  void nextMonth() {
    if (!canGoToNextMonth) return;
    final d = selectedMonth.value;
    selectedMonth.value = DateTime(d.year, d.month + 1);
    attendanceDays.clear();
    approvedLeaveDates.clear();
    holidayDates.clear();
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
    final today = _clock();
    final todayDate = DateTime(today.year, today.month, today.day);
    final employeeCodeValue = employeeCode.trim();
    final attendanceFuture = start.isAfter(todayDate)
        ? Future<dynamic>.value(null)
        : _api.getAttendanceLog(
            employeeId: current.id,
            startDate: _isoDate(start),
            endDate: _isoDate(lastDay.isAfter(todayDate) ? todayDate : lastDay),
            selectedDate:
                _isoDate(lastDay.isAfter(todayDate) ? todayDate : lastDay),
          );
    final responses = await Future.wait<dynamic>([
      attendanceFuture,
      _api.getAttendanceHolidays(),
      _api.getLeaveApprovals(
        page: 1,
        pageSize: 100,
        search: employeeCodeValue,
      ),
    ]);

    final attendanceResponse = responses[0];
    Map<String, dynamic>? attendanceData;
    var parsedDays = <AttendanceDayModel>[];
    if (attendanceResponse != null) {
      attendanceData = _unwrapMap(attendanceResponse);
      final logEmployee = attendanceData['employee'];
      if (logEmployee is Map &&
          logEmployee['id'] != null &&
          int.tryParse('${logEmployee['id']}') != current.id) {
        throw const FormatException(
          'The attendance log belongs to a different employee.',
        );
      }
      final rawDays = attendanceData['dates'];
      if (rawDays is! List || rawDays.any((item) => item is! Map)) {
        throw const FormatException(
          'The attendance log did not contain valid date records.',
        );
      }
      parsedDays = rawDays
          .map(
            (item) => AttendanceDayModel.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    }

    final leaveDates = await _loadApprovedLeaveDates(
      responses[2],
      employeeCode: employeeCodeValue,
      month: month,
    );
    final resolvedHolidayDates = _parseHolidayDates(
      responses[1],
      month: month,
      organizationId: _employeeOrganizationId,
      branchId: selectedBranchId,
    );

    attendanceLog.value = attendanceData;
    attendanceDays.assignAll(parsedDays);
    approvedLeaveDates
      ..clear()
      ..addAll(leaveDates);
    holidayDates
      ..clear()
      ..addAll(resolvedHolidayDates);
  }

  Future<Set<DateTime>> _loadApprovedLeaveDates(
    dynamic firstResponse, {
    required String employeeCode,
    required DateTime month,
  }) async {
    if (employeeCode.isEmpty) {
      throw const FormatException(
        'The selected employee has no code for matching approved leave.',
      );
    }
    final monthStart = DateTime(month.year, month.month, 1);
    final monthEnd = DateTime(month.year, month.month + 1, 0);
    final dates = <DateTime>{};
    var response = firstResponse;

    while (true) {
      final data = _unwrapMap(response);
      final rows = data['results'];
      final count = _asInt(data['count']);
      final page = _asInt(data['page']);
      final pageSize = _asInt(data['page_size']);
      if (rows is! List ||
          rows.any((item) => item is! Map) ||
          count == null ||
          page == null ||
          pageSize == null ||
          page < 1 ||
          pageSize < 1) {
        throw const FormatException(
          'The leave approvals API returned an invalid paginated response.',
        );
      }

      for (final row in rows) {
        final leave = Map<String, dynamic>.from(row as Map);
        if (leave['employee_code'] != employeeCode ||
            leave['status'] != 'APPROVED') {
          continue;
        }
        final leaveStart = _parseDateOnly(leave['start_date']);
        final leaveEnd = _parseDateOnly(leave['end_date']);
        if (leaveStart == null ||
            leaveEnd == null ||
            leaveEnd.isBefore(leaveStart)) {
          throw const FormatException(
            'An approved leave record has an invalid date range.',
          );
        }
        final firstDay =
            leaveStart.isAfter(monthStart) ? leaveStart : monthStart;
        final lastDay = leaveEnd.isBefore(monthEnd) ? leaveEnd : monthEnd;
        for (var date = firstDay;
            !date.isAfter(lastDay);
            date = date.add(const Duration(days: 1))) {
          dates.add(date);
        }
      }

      final totalPages = (count + pageSize - 1) ~/ pageSize;
      if (page >= totalPages) break;
      response = await _api.getLeaveApprovals(
        page: page + 1,
        pageSize: pageSize,
        search: employeeCode,
      );
    }
    return dates;
  }

  static Set<DateTime> _parseHolidayDates(
    dynamic response, {
    required DateTime month,
    required int? organizationId,
    required int? branchId,
  }) {
    final data = _unwrapMap(response);
    final rows = data['results'];
    if (rows is! List || rows.any((item) => item is! Map)) {
      throw const FormatException(
        'The holiday calendar API did not contain valid results.',
      );
    }

    final dates = <DateTime>{};
    for (final row in rows) {
      final holiday = Map<String, dynamic>.from(row as Map);
      final holidayOrganizationId = _positiveId(holiday['organization_id']);
      final holidayBranchId = _positiveId(holiday['branch_id']);
      if (holidayOrganizationId == null ||
          holidayOrganizationId != organizationId ||
          (holidayBranchId != null && holidayBranchId != branchId)) {
        continue;
      }
      final date = _parseDateOnly(holiday['holiday_date']);
      if (date == null) {
        throw const FormatException(
          'A holiday record has an invalid date.',
        );
      }
      if (date.year == month.year && date.month == month.month) {
        dates.add(date);
      }
    }
    return dates;
  }

  Future<void> _loadShiftSchedules(int employeeId) async {
    const pageSize = 100;
    final assignments = <Map<String, dynamic>>[];
    var page = 1;
    var totalPages = 1;

    while (page <= totalPages) {
      final response = await _api.getShiftHistory(
        employeeId,
        page: page,
        pageSize: pageSize,
      );
      final data = _unwrapMap(response);
      final results = data['results'];
      if (results is! List || results.any((item) => item is! Map)) {
        throw const FormatException(
          'Shift assignment history did not contain valid results.',
        );
      }
      assignments.addAll(
        results.map(
          (item) => Map<String, dynamic>.from(item as Map),
        ),
      );
      totalPages = int.tryParse('${data['total_pages']}') ?? page;
      page++;
    }

    final shiftIds = <int>{};
    for (final assignment in assignments) {
      final shift = assignment['shift'];
      final shiftId = shift is Map ? int.tryParse('${shift['id']}') : null;
      if (shiftId == null || shiftId <= 0) {
        throw const FormatException(
          'Shift assignment history did not include a valid shift ID.',
        );
      }
      if (_parseDateOnly(assignment['effective_from']) == null) {
        throw const FormatException(
          'Shift assignment history did not include a valid effective date.',
        );
      }
      shiftIds.add(shiftId);
    }

    final schedules = <int, Map<String, dynamic>>{};
    for (final shiftId in shiftIds) {
      final detail = _unwrapMap(await _api.getShift(shiftId));
      if (detail['schedule_history'] is! List) {
        throw const FormatException(
          'Shift details did not include schedule history.',
        );
      }
      schedules[shiftId] = detail;
    }

    shiftAssignments.assignAll(assignments);
    shiftDetails.assignAll(schedules);
  }

  void openRegularization(DateTime date) {
    selectedDate.value = DateTime(date.year, date.month, date.day);
    selectedDayDetails.clear();
    selectedFullDaySchedule.value = null;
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
    selectedFullDaySchedule.value = null;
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
      if (isSelectedFullDayRegularized) {
        await _loadSelectedFullDaySchedule(current.id, date);
      }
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
    selectedFullDaySchedule.value = null;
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
      attendanceActionMessage.value = code == 'FD'
          ? 'Full Day has been marked.'
          : 'Attendance classification updated.';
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

  Future<bool> markLeaveForSelectedDate({
    required String leaveType,
    required String duration,
    required String reason,
  }) async {
    if (!canEditSelectedDate) {
      attendanceActionError.value =
          'You do not have permission to change attendance for this date.';
      return false;
    }
    final normalizedLeaveType = leaveType.trim().toUpperCase();
    final normalizedReason = reason.trim();
    if (normalizedLeaveType.isEmpty || normalizedReason.isEmpty) {
      attendanceActionError.value = 'Leave type and reason are required.';
      return false;
    }
    if (duration != 'FULL_DAY' && duration != 'HALF_DAY') {
      attendanceActionError.value = 'Choose a valid leave duration.';
      return false;
    }
    final current = employee.value;
    final date = selectedDate.value;
    if (current == null || date == null) {
      attendanceActionError.value =
          'A selected employee and date are required.';
      return false;
    }

    isAttendanceActionBusy.value = true;
    attendanceActionError.value = '';
    attendanceActionMessage.value = '';
    try {
      final attendanceDate = _isoDate(date);
      await _api.markEmployeeLeave(
        employeeId: current.id,
        startDate: attendanceDate,
        endDate: attendanceDate,
        leaveType: normalizedLeaveType,
        duration: duration,
        reason: normalizedReason,
      );
      attendanceActionMessage.value = 'Leave marked for this date.';
      await _refreshAfterAttendanceChange();
      return true;
    } catch (error) {
      attendanceActionError.value = _errorMessage(
        error,
        fallback: 'Unable to mark leave for this date.',
      );
      return false;
    } finally {
      isAttendanceActionBusy.value = false;
    }
  }

  Future<bool> removeSelectedAttendanceAdjustment() async {
    if (isAttendanceActionBusy.value) return false;
    if (!canEditSelectedDate) {
      attendanceActionError.value =
          'You do not have permission to change attendance for this date.';
      return false;
    }
    if (!hasSelectedAttendanceAdjustment) {
      attendanceActionError.value =
          'No manual attendance correction exists for this date.';
      return false;
    }
    final current = employee.value;
    final date = selectedDate.value;
    if (current == null || date == null) {
      attendanceActionError.value =
          'A selected employee and date are required.';
      return false;
    }

    isAttendanceActionBusy.value = true;
    attendanceActionError.value = '';
    attendanceActionMessage.value = '';
    try {
      await _api.removeAttendanceAdjustment(
        employeeId: current.id,
        attendanceDate: _isoDate(date),
      );
      attendanceActionMessage.value =
          'Attendance correction removed. Original attendance restored.';
      await _refreshAfterAttendanceChange();
      return attendanceActionError.value.isEmpty;
    } catch (error) {
      attendanceActionError.value = _errorMessage(
        error,
        fallback: 'Unable to remove the attendance correction.',
      );
      return false;
    } finally {
      isAttendanceActionBusy.value = false;
    }
  }

  void reportPunchDeletionUnavailable() {
    attendanceActionMessage.value = '';
    attendanceActionError.value =
        'Punch deletion requires backend API support. No attendance data was changed.';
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

  String? calendarStatusCategoryForDate(DateTime date) {
    final key = _dateKey(date);
    final day = dayFor(key);
    final backendCategory = day == null ? null : statusCategory(day.status);
    if (day?.raw['adjusted'] == true && backendCategory != null) {
      return backendCategory;
    }
    if (day?.hasCheckIn == true) return 'present';

    final hasLeave =
        approvedLeaveDates.contains(key) || backendCategory == 'leave';
    final hasHoliday =
        holidayDates.contains(key) || backendCategory == 'holiday';
    if (hasLeave && hasHoliday) return 'conflict';
    if (hasLeave) return 'leave';
    if (hasHoliday) return 'holiday';
    return day == null ? null : 'absent';
  }

  bool hasCalendarDataForSelectedMonth() {
    final month = selectedMonth.value;
    return selectedMonthDays.isNotEmpty ||
        approvedLeaveDates.any(
          (date) => date.year == month.year && date.month == month.month,
        ) ||
        holidayDates.any(
          (date) => date.year == month.year && date.month == month.month,
        );
  }

  String? statusCategoryForDay(AttendanceDayModel? day) {
    if (day == null) return null;
    final category = statusCategory(day.status);
    if (day.raw['adjusted'] == true && category != null) return category;
    if (!day.hasCheckIn) {
      if (category != null) return category;
      final workday = _workdayForDate(day.date);
      if (workday == null) return null;
      if (workday.isWeekOff || !workday.isWorking) return 'week_off';
      return 'absent';
    }

    if (const {
      'leave',
      'sandwich_leave',
      'holiday',
      'week_off',
      'half_day',
    }.contains(category)) {
      return category;
    }

    return 'present';
  }

  bool hasPunchErrorForDay(AttendanceDayModel? day) {
    if (day == null || !day.hasCheckIn || day.raw['adjusted'] == true) {
      return false;
    }
    final category = statusCategory(day.status);
    if (const {
      'leave',
      'sandwich_leave',
      'holiday',
      'week_off',
      'half_day',
    }.contains(category)) {
      return false;
    }

    final workday = _workdayForDate(day.date);
    if (workday == null ||
        !workday.isWorking ||
        workday.isWeekOff ||
        workday.requiredSeconds == null ||
        workday.shiftEnd == null) {
      return false;
    }

    final workedSeconds = day.completedWorkingSeconds;
    final observedSeconds =
        workedSeconds ?? day.observedWorkingSecondsAt(_clock());
    // A late employee who is still punched in has until the adjusted end.
    final stillPunchedIn =
        day.sessions.isNotEmpty && day.sessions.last['check_out_at'] == null;
    final deadline = stillPunchedIn
        ? _adjustedShiftEnd(day, workday) ?? workday.shiftEnd!
        : workday.shiftEnd!;
    return !_clock().isBefore(deadline) &&
        observedSeconds != null &&
        observedSeconds < workday.requiredSeconds!;
  }

  bool hasLateForDay(AttendanceDayModel? day) {
    if (day == null || !day.hasCheckIn || day.raw['adjusted'] == true) {
      return false;
    }
    final category = statusCategory(day.status);
    if (category == 'late') return true;
    if (const {
      'leave',
      'sandwich_leave',
      'holiday',
      'week_off',
      'half_day',
    }.contains(category)) {
      return false;
    }

    final workday = _workdayForDate(day.date);
    if (workday == null ||
        !workday.isWorking ||
        workday.isWeekOff ||
        workday.shiftStart == null) {
      return false;
    }
    final checkIn = DateTime.tryParse(day.checkIn ?? '');
    return checkIn != null && checkIn.toLocal().isAfter(workday.shiftStart!);
  }

  /// Shift end pushed forward by the check-in delay. Null when the day has
  /// no check-in or no assigned working shift.
  DateTime? adjustedShiftEndForDay(AttendanceDayModel? day) {
    if (day == null || !day.hasCheckIn) return null;
    final workday = _workdayForDate(day.date);
    if (workday == null || !workday.isWorking || workday.isWeekOff) {
      return null;
    }
    return _adjustedShiftEnd(day, workday);
  }

  bool isFullShiftComplete(AttendanceDayModel? day) {
    if (day == null || !day.hasCheckIn) return false;
    final category = statusCategory(day.status);
    if (const {
      'absent',
      'leave',
      'sandwich_leave',
      'holiday',
      'week_off',
      'half_day',
    }.contains(category)) {
      return false;
    }
    final workday = _workdayForDate(day.date);
    final workedSeconds = day.completedWorkingSeconds;
    if (workday == null ||
        !workday.isWorking ||
        workday.isWeekOff ||
        workday.requiredSeconds == null ||
        workedSeconds == null ||
        workedSeconds < workday.requiredSeconds!) {
      return false;
    }
    // A manual correction overrides punch timings.
    if (day.raw['adjusted'] == true) return true;

    final adjustedEnd = _adjustedShiftEnd(day, workday);
    if (adjustedEnd == null || _clock().isBefore(adjustedEnd)) return false;
    if (day.sessions.isEmpty) return true;
    final checkOut = _parseLocalMinute(day.sessions.last['check_out_at']);
    return checkOut != null && !checkOut.isBefore(adjustedEnd);
  }

  static DateTime? _adjustedShiftEnd(
    AttendanceDayModel day,
    _AssignedWorkday workday,
  ) {
    final shiftStart = workday.shiftStart;
    final shiftEnd = workday.shiftEnd;
    final checkIn = _parseLocalMinute(day.checkIn);
    if (shiftStart == null || shiftEnd == null || checkIn == null) {
      return null;
    }
    // Early check-in does not move the shift end earlier.
    final delay = checkIn.difference(shiftStart);
    return delay > Duration.zero ? shiftEnd.add(delay) : shiftEnd;
  }

  /// Local time without seconds, so 9:05:40 counts as 9:05.
  static DateTime? _parseLocalMinute(dynamic value) {
    if (value == null) return null;
    final parsed = DateTime.tryParse('$value')?.toLocal();
    if (parsed == null) return null;
    return DateTime(
      parsed.year,
      parsed.month,
      parsed.day,
      parsed.hour,
      parsed.minute,
    );
  }

  Future<void> _loadSelectedFullDaySchedule(
    int employeeId,
    DateTime date,
  ) async {
    final workday = _workdayForDate(date);
    if (workday == null ||
        !workday.isWorking ||
        workday.shiftId == null ||
        workday.shiftStart == null ||
        workday.shiftEnd == null) {
      return;
    }

    final workDate = _isoDate(date);
    final response = await _api.resolveAttendancePolicy(
      employeeId: employeeId,
      workDate: workDate,
    );
    final policy = _unwrapMap(response);
    if (int.tryParse('${policy['employee_id']}') != employeeId ||
        policy['work_date'] != workDate) {
      throw const FormatException(
        'The attendance policy response does not match the selected employee and date.',
      );
    }
    if (policy['resolved'] is! bool) {
      throw const FormatException(
        'The attendance policy response did not specify whether a policy was resolved.',
      );
    }

    final grossSeconds =
        workday.shiftEnd!.difference(workday.shiftStart!).inSeconds;
    if (grossSeconds <= 0) return;

    var breakSeconds = workday.scheduledBreakSeconds;
    var excludedBreakSeconds = breakSeconds;
    if (policy['resolved'] == true) {
      final version = policy['version'];
      if (version is! Map || version['breaks'] is! List) {
        throw const FormatException(
          'The resolved attendance policy did not include its break configuration.',
        );
      }
      final rawBreaks = version['breaks'] as List;
      if (rawBreaks.any((item) => item is! Map)) {
        throw const FormatException(
          'The resolved attendance policy contained invalid break data.',
        );
      }
      final activeBreaks = rawBreaks
          .map((item) => Map<String, dynamic>.from(item as Map))
          .where((item) => item['is_active'] == true)
          .toList();
      final applicableBreaks = <Map<String, dynamic>>[];
      for (final item in activeBreaks) {
        final rawShiftId = item['shift_id'];
        final shiftId = rawShiftId == null ? null : int.tryParse('$rawShiftId');
        if (rawShiftId != null && shiftId == null) {
          throw const FormatException(
            'The resolved attendance policy contained an invalid shift ID.',
          );
        }
        if (shiftId == null || shiftId == workday.shiftId) {
          applicableBreaks.add(item);
        }
      }
      final shiftBreaks =
          applicableBreaks.where((item) => item['shift_id'] != null).toList();
      final selectedBreaks = shiftBreaks.isNotEmpty
          ? shiftBreaks
          : applicableBreaks.where((item) => item['shift_id'] == null).toList();
      if (selectedBreaks.isNotEmpty) {
        var totalScheduledBreakSeconds = 0;
        var unpaidBreakSeconds = 0;
        for (final item in selectedBreaks) {
          final seconds = _timeDurationSeconds(
            item['start_time'],
            item['end_time'],
          );
          if (seconds == null || seconds <= 0) {
            throw const FormatException(
              'The resolved attendance policy contained invalid break times.',
            );
          }
          totalScheduledBreakSeconds += seconds;
          switch (item['break_type']) {
            case 'PAID':
              break;
            case 'UNPAID':
              unpaidBreakSeconds += seconds;
            default:
              throw const FormatException(
                'The resolved attendance policy contained an unsupported break type.',
              );
          }
        }
        breakSeconds = totalScheduledBreakSeconds;
        excludedBreakSeconds = unpaidBreakSeconds;
      }
    }

    if (excludedBreakSeconds == null) return;
    final workingSeconds = grossSeconds > excludedBreakSeconds
        ? grossSeconds - excludedBreakSeconds
        : 0;
    selectedFullDaySchedule.value = _ScheduledFullDayHours(
      workingSeconds: workingSeconds,
      breakSeconds: breakSeconds,
    );
  }

  _AssignedWorkday? _workdayForDate(DateTime date) {
    final weekday = _weekdayName(date.weekday);
    Map<String, dynamic>? assignment;
    for (final item in shiftAssignments) {
      final effectiveFrom = _parseDateOnly(item['effective_from']);
      final effectiveTo = _parseDateOnly(item['effective_to']);
      if (effectiveFrom != null &&
          !date.isBefore(effectiveFrom) &&
          (effectiveTo == null || !date.isAfter(effectiveTo))) {
        assignment = item;
        break;
      }
    }
    if (assignment == null) return null;

    final weekOffDays = assignment['week_off_days'];
    final isWeekOff = weekOffDays is List &&
        weekOffDays.any((day) => '$day'.toUpperCase() == weekday);
    final shift = assignment['shift'];
    final shiftId = shift is Map ? int.tryParse('${shift['id']}') : null;
    if (shiftId == null || shiftId <= 0) {
      return _AssignedWorkday(
        isWorking: false,
        isWeekOff: isWeekOff,
      );
    }
    final detail = shiftDetails[shiftId];
    final revisions = detail?['schedule_history'];
    if (revisions is! List) {
      return _AssignedWorkday(
        isWorking: false,
        isWeekOff: isWeekOff,
      );
    }

    Map<String, dynamic>? selectedRevision;
    DateTime? selectedEffectiveFrom;
    for (final item in revisions.whereType<Map>()) {
      final revision = Map<String, dynamic>.from(item);
      final effectiveFrom = _parseDateOnly(revision['effective_from']);
      if (effectiveFrom == null ||
          date.isBefore(effectiveFrom) ||
          (selectedEffectiveFrom != null &&
              !effectiveFrom.isAfter(selectedEffectiveFrom))) {
        continue;
      }
      selectedRevision = revision;
      selectedEffectiveFrom = effectiveFrom;
    }
    final days = selectedRevision?['days'];
    if (days is! List) {
      return _AssignedWorkday(
        isWorking: false,
        isWeekOff: isWeekOff,
      );
    }
    Map<String, dynamic>? shiftDay;
    for (final item in days.whereType<Map>()) {
      if ('${item['weekday']}'.toUpperCase() == weekday) {
        shiftDay = Map<String, dynamic>.from(item);
        break;
      }
    }
    if (shiftDay == null) {
      return _AssignedWorkday(
        isWorking: false,
        isWeekOff: isWeekOff,
      );
    }

    final isWorking = shiftDay['is_working'] == true;
    if (!isWorking) {
      return _AssignedWorkday(
        isWorking: false,
        isWeekOff: isWeekOff,
      );
    }
    final start = _shiftDateTime(date, shiftDay['start_time']);
    final end = _shiftDateTime(date, shiftDay['end_time']);
    if (start == null || end == null) {
      return _AssignedWorkday(
        isWorking: true,
        isWeekOff: isWeekOff,
        shiftStart: start,
      );
    }
    final endsNextDay = shiftDay['ends_next_day'] == true;
    final shiftEnd = endsNextDay ? end.add(const Duration(days: 1)) : end;
    if (shiftEnd.isBefore(start)) {
      return _AssignedWorkday(
        isWorking: true,
        isWeekOff: isWeekOff,
        shiftId: shiftId,
        shiftStart: start,
      );
    }

    final requiredSeconds = _asSeconds(shiftDay['scheduled_working_seconds']);
    final scheduledBreakSeconds = _scheduledBreakSeconds(
      date,
      shiftDay['break_start_time'],
      shiftDay['break_end_time'],
      start,
      shiftEnd,
      endsNextDay,
    );
    return _AssignedWorkday(
      isWorking: true,
      isWeekOff: isWeekOff,
      shiftId: shiftId,
      requiredSeconds: requiredSeconds != null && requiredSeconds > 0
          ? requiredSeconds
          : null,
      scheduledBreakSeconds: scheduledBreakSeconds,
      shiftStart: start,
      shiftEnd: shiftEnd,
    );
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
    final punchErrorDates = <DateTime>{};
    final lateDates = <DateTime>{};
    final dates = <DateTime>{
      for (final item in selectedMonthDays) _dateKey(item.date),
      for (final date in approvedLeaveDates)
        if (date.year == selectedMonth.value.year &&
            date.month == selectedMonth.value.month)
          date,
      for (final date in holidayDates)
        if (date.year == selectedMonth.value.year &&
            date.month == selectedMonth.value.month)
          date,
    };
    for (final date in dates) {
      final category = calendarStatusCategoryForDate(date);
      if (category != null && category != 'conflict') {
        categoriesByDate[date] = category;
      }
    }
    for (final item in selectedMonthDays) {
      if (hasPunchErrorForDay(item)) {
        punchErrorDates
            .add(DateTime(item.date.year, item.date.month, item.date.day));
      }
      if (hasLateForDay(item)) {
        lateDates.add(DateTime(item.date.year, item.date.month, item.date.day));
      }
    }
    for (final category in categoriesByDate.values) {
      counts.update(category, (value) => value + 1, ifAbsent: () => 1);
    }
    if (punchErrorDates.isNotEmpty) {
      counts['punch_error'] = punchErrorDates.length;
    }
    if (lateDates.isNotEmpty) {
      counts['late'] = lateDates.length;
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

    if (id == null || id <= 0) {
      Get.snackbar(
        'Error',
        'Employee ID not found.',
      );
      return;
    }

    if (key == 'basic') {
      Get.toNamed(
        EmployeeManagementRoutes.employeeProfile,
        arguments: id,
      );
      return;
    }

    try {
      if (key == 'shift') {
        await _api.getShiftHistory(id);
        Get.snackbar('Manage Shift', 'Shift history loaded.');
      } else if (key == 'documents') {
        await _api.getDocuments(id);
        Get.snackbar('Document Library', 'Employee documents loaded.');
      } else {
        Get.snackbar(
          key,
          'இந்த feature-க்கு API route வழங்கப்படவில்லை.',
        );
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

  static DateTime _dateKey(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static int? _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return value == null ? null : int.tryParse('$value');
  }

  static int? _positiveId(dynamic value) {
    if (value is Map) value = value['id'] ?? value['pk'];
    final parsed = _asInt(value);
    return parsed != null && parsed > 0 ? parsed : null;
  }

  static DateTime? _parseDateOnly(dynamic value) {
    if (value == null) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch('$value');
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final parsed = DateTime(year, month, day);
    return parsed.year == year && parsed.month == month && parsed.day == day
        ? parsed
        : null;
  }

  static DateTime? _shiftDateTime(DateTime date, dynamic value) {
    if (value == null) return null;
    final match =
        RegExp(r'^(\d{2}):(\d{2})(?::(\d{2}))?$').firstMatch('$value');
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    final second = int.tryParse(match.group(3) ?? '0') ?? 0;
    if (hour > 23 || minute > 59 || second > 59) return null;
    return DateTime(date.year, date.month, date.day, hour, minute, second);
  }

  static int? _scheduledBreakSeconds(
    DateTime date,
    dynamic breakStartValue,
    dynamic breakEndValue,
    DateTime shiftStart,
    DateTime shiftEnd,
    bool endsNextDay,
  ) {
    if (breakStartValue == null && breakEndValue == null) return 0;
    if (breakStartValue == null || breakEndValue == null) return null;
    var breakStart = _shiftDateTime(date, breakStartValue);
    var breakEnd = _shiftDateTime(date, breakEndValue);
    if (breakStart == null || breakEnd == null) return null;
    if (endsNextDay) {
      if (!breakStart.isAfter(shiftStart)) {
        breakStart = breakStart.add(const Duration(days: 1));
      }
      if (!breakEnd.isAfter(shiftStart)) {
        breakEnd = breakEnd.add(const Duration(days: 1));
      }
    }
    if (breakStart.isBefore(shiftStart) ||
        breakEnd.isAfter(shiftEnd) ||
        !breakEnd.isAfter(breakStart)) {
      return null;
    }
    return breakEnd.difference(breakStart).inSeconds;
  }

  static int? _timeDurationSeconds(dynamic startValue, dynamic endValue) {
    final start = _shiftDateTime(DateTime(2000), startValue);
    final end = _shiftDateTime(DateTime(2000), endValue);
    if (start == null || end == null || !end.isAfter(start)) return null;
    return end.difference(start).inSeconds;
  }

  static int? _asSeconds(dynamic value) {
    if (value is num) return value.toInt();
    return value == null ? null : int.tryParse('$value');
  }

  static String _weekdayName(int weekday) => const [
        'MONDAY',
        'TUESDAY',
        'WEDNESDAY',
        'THURSDAY',
        'FRIDAY',
        'SATURDAY',
        'SUNDAY',
      ][weekday - 1];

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

class _AssignedWorkday {
  const _AssignedWorkday({
    required this.isWorking,
    required this.isWeekOff,
    this.shiftId,
    this.requiredSeconds,
    this.scheduledBreakSeconds,
    this.shiftStart,
    this.shiftEnd,
  });

  final bool isWorking;
  final bool isWeekOff;
  final int? shiftId;
  final int? requiredSeconds;
  final int? scheduledBreakSeconds;
  final DateTime? shiftStart;
  final DateTime? shiftEnd;
}

class _ScheduledFullDayHours {
  const _ScheduledFullDayHours({
    required this.workingSeconds,
    required this.breakSeconds,
  });

  final int workingSeconds;
  final int? breakSeconds;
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