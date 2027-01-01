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

  bool get isSelectedFullDayRegularized {
    final detailStatus = selectedDayDetails['status'];
    if (_asSeconds(selectedDayDetails['credited_working_seconds']) != null &&
        statusCategory('$detailStatus') == 'present') {
      return true;
    }
    return isFullDayRegularized(selectedAttendanceDay);
  }

  bool get hasSelectedAttendanceAdjustment =>
      selectedAttendanceDay?.raw['adjusted'] == true;

  bool isFullDayRegularized(AttendanceDayModel? day) {
    if (day?.raw['adjusted'] != true) return false;
    final classification =
        day?.raw['classification'] ?? day?.raw['classification_display'];
    return statusCategory('$classification') == 'present';
  }

  int? assignedShiftDurationSecondsFor(DateTime date) =>
      dayFor(date)?.scheduledWorkingSeconds;

  int? get selectedFullDayWorkingSeconds =>
      _asSeconds(selectedDayDetails['credited_working_seconds']) ??
      selectedAttendanceDay?.creditedWorkingSeconds;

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
    final endDate = lastDay.isAfter(todayDate) ? todayDate : lastDay;
    final selected = selectedDate.value;
    final selectedLogDate = selected != null &&
            !selected.isBefore(start) &&
            !selected.isAfter(endDate)
        ? selected
        : endDate;
    final attendanceFuture = start.isAfter(todayDate)
        ? Future<dynamic>.value(null)
        : _api.getAttendanceLog(
            employeeId: current.id,
            startDate: _isoDate(start),
            endDate: _isoDate(endDate),
            selectedDate: _isoDate(selectedLogDate),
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
      if (rawDays.any((item) {
        final calculation = (item as Map)['calculation'];
        final primaryStatus =
            calculation is Map ? calculation['primary_status'] : null;
        return primaryStatus is! String || primaryStatus.trim().isEmpty;
      })) {
        throw const FormatException(
          'The attendance log did not include backend attendance status calculations.',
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
      selectedDayDetails.clear();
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
      final refreshed = await _refreshAfterAttendanceChange();
      if (!refreshed) return false;
      if (code == 'FD') {
        if (!isSelectedFullDayRegularized) {
          attendanceActionError.value =
              'The attendance GET response did not confirm Full Day status.';
          return false;
        }
        if (selectedFullDayWorkingSeconds == null) {
          attendanceActionError.value =
              'The attendance GET response did not include the saved '
              'credited_working_seconds value.';
          return false;
        }
      }
      attendanceActionMessage.value = code == 'FD'
          ? 'Full Day has been marked.'
          : 'Attendance classification updated.';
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
      final refreshed = await _refreshAfterAttendanceChange();
      if (!refreshed) return false;
      if (hasSelectedAttendanceAdjustment) {
        attendanceActionError.value =
            'The attendance GET response still shows the manual correction.';
        return false;
      }
      attendanceActionMessage.value =
          'Attendance correction removed. Original attendance restored.';
      return true;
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

  Future<bool> _refreshAfterAttendanceChange() async {
    try {
      await _loadMonthAttendance();
      await loadSelectedDate();
      return attendanceActionError.value.isEmpty;
    } catch (error) {
      attendanceActionError.value =
          'Saved successfully, but attendance could not refresh: '
          '${_errorMessage(error, fallback: 'Please refresh manually.')}';
      return false;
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
    final hasLeave =
        approvedLeaveDates.contains(key) || backendCategory == 'leave';
    final hasHoliday =
        holidayDates.contains(key) || backendCategory == 'holiday';
    if (day?.hasCheckIn == true) {
      if (backendCategory == 'present') return 'present';
      if (hasLeave && hasHoliday) return 'conflict';
      if (hasLeave) return 'leave';
      if (hasHoliday) return 'holiday';
      if (backendCategory == 'absent') return 'absent';
      if (backendCategory == 'week_off') return null;
      return 'incomplete';
    }

    if (hasLeave && hasHoliday) return 'conflict';
    if (hasLeave) return 'leave';
    if (hasHoliday) return 'holiday';
    if (backendCategory == 'present') return 'present';
    if (backendCategory == 'absent') return 'absent';
    if (const {'half_day', 'review', 'punch_error'}.contains(backendCategory)) {
      return 'incomplete';
    }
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
    if (category == 'present' || category == 'absent') return category;
    if (const {'half_day', 'review', 'punch_error'}.contains(category)) {
      return 'incomplete';
    }
    if (category != null) return category;
    return day.hasCheckIn ? 'incomplete' : 'absent';
  }

  String? attendanceIssueForDay(AttendanceDayModel? day) {
    if (day == null || day.raw['adjusted'] == true) return null;
    if (day.hasMissingPunch) return 'Punch Error';
    if (day.hasCalculationReason('MINIMUM_WORKING_DURATION_NOT_MET')) {
      return 'Insufficient Hours';
    }
    return null;
  }

  bool hasPunchErrorForDay(AttendanceDayModel? day) =>
      attendanceIssueForDay(day) == 'Punch Error';

  bool hasLateForDay(AttendanceDayModel? day) {
    return day != null && day.raw['adjusted'] != true && day.isLate;
  }

  bool isFullShiftComplete(AttendanceDayModel? day) {
    return day?.calculation?['primary_status'] == 'FD';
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
    final insufficientHoursDates = <DateTime>{};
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
      if (attendanceIssueForDay(item) == 'Insufficient Hours') {
        insufficientHoursDates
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
    if (insufficientHoursDates.isNotEmpty) {
      counts['insufficient_hours'] = insufficientHoursDates.length;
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
    if (value == 'review' || value.contains('incomplete')) {
      return 'incomplete';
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

  static int? _asSeconds(dynamic value) {
    if (value is num) return value.toInt();
    return value == null ? null : int.tryParse('$value');
  }

  static String _errorMessage(
    Object error, {
    required String fallback,
  }) {
    if (error is FormatException) return error.message;
    if (error is DioException) {
      final response = error.response?.data;
      if (response is Map) {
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
        final message = response['message'] ?? response['detail'];
        if (message != null && '$message'.trim().isNotEmpty) return '$message';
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
