import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../controllers/employee_insights_controller.dart';
import '../models/attendance_day_model.dart';

TextStyle _inter(TextStyle style) => GoogleFonts.inter(textStyle: style);

class RegularizationView extends GetView<EmployeeInsightsController> {
  const RegularizationView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.employeeBackground,
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showQuickActions(context),
        tooltip: 'Quick Actions',
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: AppColors.surface,
        elevation: 4,
        shape: const CircleBorder(),
        child: const Icon(Icons.bolt_rounded, size: 30),
      ),
      body: SafeArea(
        child: Obx(() {
          final date = controller.selectedDate.value;
          final day = controller.selectedAttendanceDay;
          final details = controller.selectedDayDetails;
          final fullDayRegularized = controller.isSelectedFullDayRegularized;
          final calendarStatus = day?.classificationDisplay;
          final calendarCategory = controller.statusCategoryForDay(day) ??
              EmployeeInsightsController.statusCategory(calendarStatus ?? '');
          final calendarStatusIsPrimary = const {
            'leave',
            'sandwich_leave',
            'holiday',
            'week_off',
            'half_day',
            'incomplete',
          }.contains(calendarCategory);
          final status = fullDayRegularized
              ? day?.classificationDisplay ?? 'Full Day'
              : calendarCategory == 'present'
                  ? 'Present'
                  : calendarCategory == 'absent'
                      ? 'Absent'
                      : calendarCategory == 'incomplete'
                          ? 'Incomplete'
                          : calendarStatusIsPrimary
                              ? calendarStatus ?? 'No attendance record'
                              : _readText(details['status']) ??
                                  calendarStatus ??
                                  day?.status ??
                                  'No attendance record';
          final statusColor = _statusColor(status);
          final attendanceIssue = controller.attendanceIssueForDay(day);
          final isLate = controller.hasLateForDay(day);

          return RefreshIndicator(
            onRefresh: controller.refreshAttendance,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.pagePadding,
                12,
                AppDimensions.pagePadding,
                100,
              ),
              children: [
                _header(context, date),
                const SizedBox(height: 16),
                if (controller.isRegularizationLoading.value)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                if (controller.attendanceActionError.value.isNotEmpty) ...[
                  _messageBox(
                    controller.attendanceActionError.value,
                    color: AppColors.error,
                    background: AppColors.errorBackground,
                  ),
                  const SizedBox(height: 12),
                ],
                if (controller.attendanceActionMessage.value.isNotEmpty) ...[
                  _messageBox(
                    controller.attendanceActionMessage.value,
                    color: AppColors.successDark,
                    background: AppColors.successBackground,
                  ),
                  const SizedBox(height: 12),
                ],
                _statusBanner(
                  context,
                  status,
                  statusColor,
                  fullDayRegularized: fullDayRegularized,
                ),
                if (isLate || attendanceIssue != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (isLate)
                        _attendanceInfoLabel(
                          'Late',
                          AppColors.calendarWarning,
                          Icons.watch_later_rounded,
                        ),
                      if (attendanceIssue != null)
                        _attendanceInfoLabel(
                          attendanceIssue,
                          AppColors.error,
                          Icons.warning_amber_rounded,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                _workingHoursCard(details, day),
                const SizedBox(height: 22),
                _activitySection(context, details, day),
                if (!controller.canEditSelectedDate) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Attendance changes are unavailable for this date or '
                    'your account does not have edit permission.',
                    textAlign: TextAlign.center,
                    style: _inter(
                      AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        }),
      ),
    );
  }

  // ───────────────────────── Header ─────────────────────────

  Widget _header(BuildContext context, DateTime? date) {
    final subtitle = '${controller.employeeName}'
        '${controller.employeeCode.isEmpty ? '' : ' · ID: ${controller.employeeCode}'}';
    return Row(
      children: [
        IconButton(
          onPressed: Get.back,
          tooltip: 'Back to Insights',
          icon: const Icon(Icons.arrow_back),
          color: AppColors.employeeInk,
        ),
        const SizedBox(width: 2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Regularization',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _inter(
                  AppTextStyles.screenTitle.copyWith(
                    color: AppColors.employeeInk,
                    fontWeight: AppTextStyles.weightExtraBold,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _inter(
                  AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _dateChip(context, date),
      ],
    );
  }

  Widget _dateChip(BuildContext context, DateTime? date) {
    return Material(
      color: AppColors.insightBasicBackground,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          final today = DateTime.now();
          final initial = date == null || date.isAfter(today)
              ? DateTime(today.year, today.month, today.day)
              : date;
          final selected = await showDatePicker(
            context: context,
            initialDate: initial,
            firstDate: DateTime(1900),
            lastDate: DateTime(today.year, today.month, today.day),
          );
          if (selected != null) {
            await controller.selectRegularizationDate(selected);
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 16,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: 6),
              Text(
                date == null
                    ? 'Select date'
                    : DateFormat('d MMM yyyy').format(date),
                style: _inter(
                  AppTextStyles.label.copyWith(
                    color: AppColors.primaryBlue,
                    fontWeight: AppTextStyles.weightBold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────────────────── Status banner ─────────────────────────

  Widget _statusBanner(
    BuildContext context,
    String status,
    Color color, {
    required bool fullDayRegularized,
  }) {
    final category = EmployeeInsightsController.statusCategory(status);
    final text = switch (category) {
      'present' => 'Present',
      'half_day' => 'Half day has been marked',
      'absent' => 'Absent',
      _ => status.isEmpty ? 'No attendance record' : status,
    };
    final canEdit = controller.attendanceLog.value?['can_edit'] == true &&
        controller.selectedAttendanceDay?.editable == true;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .25)),
      ),
      child: Row(
        children: [
          Icon(Icons.fact_check_outlined, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _inter(
                AppTextStyles.cardTitle.copyWith(
                  color: AppColors.employeeInk,
                  fontWeight: AppTextStyles.weightSemiBold,
                ),
              ),
            ),
          ),
          if (controller.hasSelectedAttendanceAdjustment)
            Tooltip(
              message: 'Delete attendance correction',
              child: IconButton(
                onPressed: canEdit && !controller.isAttendanceActionBusy.value
                    ? () => _confirmRemoveAttendanceAdjustment(context)
                    : null,
                tooltip: 'Delete attendance correction',
                icon: controller.isAttendanceActionBusy.value
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_outline_rounded),
              ),
            )
          else if (canEdit)
            const Icon(Icons.verified_user_outlined, color: AppColors.muted),
        ],
      ),
    );
  }

  Widget _attendanceInfoLabel(
    String label,
    Color color,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: .25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: _inter(
              AppTextStyles.bodySmall.copyWith(
                color: color,
                fontWeight: AppTextStyles.weightSemiBold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── Working hours ─────────────────────────

  Widget _workingHoursCard(
    Map<String, dynamic> details,
    AttendanceDayModel? day,
  ) {
    final fullDayRegularized = controller.isSelectedFullDayRegularized;
    final workingSeconds = fullDayRegularized
        ? controller.selectedFullDayWorkingSeconds
        : _readInt(details['working_seconds']) ?? day?.workingSeconds;
    final breakSeconds = fullDayRegularized
        ? null
        : _readInt(details['break_seconds']) ?? day?.breakSeconds;
    final breakDisplay = fullDayRegularized
        ? null
        : _readText(details['break_hours_display']) ?? day?.breakHoursDisplay;

    String two(int v) => v.toString().padLeft(2, '0');
    final hours = workingSeconds == null ? '--' : two(workingSeconds ~/ 3600);
    final minutes =
        workingSeconds == null ? '--' : two((workingSeconds % 3600) ~/ 60);
    final seconds = workingSeconds == null ? '--' : two(workingSeconds % 60);

    final breakText = breakSeconds == null
        ? (breakDisplay ?? '--')
        : '${breakSeconds ~/ 3600}h:${two((breakSeconds % 3600) ~/ 60)}m';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.employeeCardBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.employeeInk.withValues(alpha: .06),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              'WORKING HOURS',
              style: _inter(
                AppTextStyles.label.copyWith(
                  color: AppColors.textSecondary,
                  letterSpacing: 1.4,
                  fontWeight: AppTextStyles.weightSemiBold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _timeUnit(hours, 'HOUR'),
              _timeSeparator(),
              _timeUnit(minutes, 'MIN'),
              _timeSeparator(),
              _timeUnit(seconds, 'SEC'),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.calendarWarning.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.calendarWarning.withValues(alpha: .28),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.calendarWarning.withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.schedule_rounded,
                    size: 20,
                    color: AppColors.calendarWarning,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'BREAK',
                    style: _inter(
                      AppTextStyles.label.copyWith(
                        color: AppColors.textSecondary,
                        letterSpacing: 1.2,
                        fontWeight: AppTextStyles.weightSemiBold,
                      ),
                    ),
                  ),
                ),
                Text(
                  breakText,
                  style: _inter(
                    AppTextStyles.cardTitle.copyWith(
                      color: AppColors.employeeInk,
                      fontWeight: AppTextStyles.weightExtraBold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeUnit(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 76),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(18),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: _inter(
                    AppTextStyles.screenTitle.copyWith(
                      fontSize: AppTextStyles.size36,
                      fontWeight: AppTextStyles.weightExtraBold,
                      color: AppColors.employeeInk,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            style: _inter(
              AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
                letterSpacing: 1.2,
                fontWeight: AppTextStyles.weightSemiBold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeSeparator() {
    Widget dot() => Container(
          width: 5,
          height: 5,
          decoration: const BoxDecoration(
            color: AppColors.borderStrong,
            shape: BoxShape.circle,
          ),
        );
    return SizedBox(
      width: 18,
      height: 76,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [dot(), const SizedBox(height: 8), dot()],
      ),
    );
  }

  // ───────────────────────── Activity ─────────────────────────

  Widget _activitySection(
    BuildContext context,
    Map<String, dynamic> details,
    AttendanceDayModel? day,
  ) {
    final detailSessions = details['sessions'];
    final sessions = detailSessions is List
        ? detailSessions
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList()
        : day?.sessions ?? const <Map<String, dynamic>>[];
    final canAdd = !controller.isAttendanceActionBusy.value &&
        controller.canEditSelectedDate;
    final canDelete = controller.canEditSelectedDate;

    if (sessions.isEmpty) {
      return _emptyPunchState(context, canAdd);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Your Activity',
                style: _inter(
                  AppTextStyles.sectionHeading.copyWith(
                    color: AppColors.employeeInk,
                    fontWeight: AppTextStyles.weightBold,
                  ),
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: canAdd ? () => _addPunch(context) : null,
              icon: const Icon(Icons.add, size: 18),
              label: Text('Add Punch', style: _inter(AppTextStyles.textButton)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryBlue,
                side: const BorderSide(color: AppColors.primaryBlue),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _panel(
          child: Column(
            children: [
              for (var index = 0; index < sessions.length; index++)
                _sessionTimelineItem(
                  context,
                  sessions[index],
                  index == sessions.length - 1,
                  canDelete,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _emptyPunchState(BuildContext context, bool canAdd) {
    return Column(
      children: [
        const Divider(color: AppColors.border, height: 1),
        const SizedBox(height: 36),
        Container(
          width: 150,
          height: 150,
          decoration: const BoxDecoration(
            color: AppColors.insightBasicBackground,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: .7),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.folder_open_rounded,
                size: 44,
                color: AppColors.primaryBlue,
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'No Punch',
          style: _inter(
            AppTextStyles.sectionHeading.copyWith(
              color: AppColors.employeeInk,
              fontWeight: AppTextStyles.weightExtraBold,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            "It's all empty here. No punch has been registered so far",
            textAlign: TextAlign.center,
            style: _inter(
              AppTextStyles.body.copyWith(
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        ElevatedButton(
          onPressed: canAdd ? () => _addPunch(context) : null,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(190, 52),
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: AppColors.surface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            'Add Punch',
            style: _inter(
              AppTextStyles.button
                  .copyWith(fontWeight: AppTextStyles.weightSemiBold),
            ),
          ),
        ),
      ],
    );
  }

  Widget _sessionTimelineItem(
    BuildContext context,
    Map<String, dynamic> session,
    bool isLast,
    bool canDelete,
  ) {
    final checkIn = _readNestedMap(session['check_in']);
    final checkOut = _readNestedMap(session['check_out']);
    final checkInAt =
        _readText(checkIn?['time']) ?? _readText(session['check_in_at']);
    final checkOutAt =
        _readText(checkOut?['time']) ?? _readText(session['check_out_at']);
    final source = _readText(session['source']);
    final latitude = checkIn?['latitude'];
    final longitude = checkIn?['longitude'];
    final location =
        latitude != null && longitude != null ? '$latitude, $longitude' : null;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlue,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primaryBlue.withValues(alpha: .22),
                      width: 3,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: AppColors.border),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (checkInAt != null)
                    _punchRow(
                      context: context,
                      label: 'Punch In',
                      time: checkInAt,
                      color: AppColors.successDark,
                      icon: Icons.login_rounded,
                      canDelete: canDelete,
                    ),
                  if (checkOutAt != null) ...[
                    if (checkInAt != null) const SizedBox(height: 12),
                    _punchRow(
                      context: context,
                      label: 'Punch Out',
                      time: checkOutAt,
                      color: AppColors.error,
                      icon: Icons.logout_rounded,
                      canDelete: canDelete,
                    ),
                  ],
                  if (source != null || location != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      [
                        if (source != null) 'Method: $source',
                        if (location != null) 'Location: $location',
                      ].join(' · '),
                      style: _inter(
                        AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _punchRow({
    required BuildContext context,
    required String label,
    required String time,
    required Color color,
    required IconData icon,
    required bool canDelete,
  }) {
    final parsed = DateTime.tryParse(time);
    final formattedTime =
        parsed == null ? time : DateFormat.jm().format(parsed.toLocal());
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: _inter(AppTextStyles.body.copyWith(color: color)),
          ),
        ),
        Text(
          formattedTime,
          style: _inter(
            AppTextStyles.label.copyWith(color: AppColors.employeeInk),
          ),
        ),
        if (canDelete)
          IconButton(
            onPressed: controller.isAttendanceActionBusy.value
                ? null
                : () => _confirmDeletePunch(context),
            tooltip: 'Delete $label',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: AppColors.error,
            ),
          ),
      ],
    );
  }

  // ───────────────────────── Actions ─────────────────────────

  Future<void> _addPunch(BuildContext context) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      helpText:
          'Add ${controller.nextPunchAction == 'CHECK_IN' ? 'Punch In' : 'Punch Out'}',
    );
    if (time != null) await controller.addAttendancePunch(time);
  }

  Future<void> _showQuickActions(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _QuickActionsSheet(controller: controller),
    );
  }

  Future<void> _confirmRemoveAttendanceAdjustment(
    BuildContext context,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          'Delete Attendance Correction?',
          style: _inter(
            AppTextStyles.cardTitle.copyWith(color: AppColors.employeeInk),
          ),
        ),
        content: Text(
          'This removes the manual correction and reloads the original '
          'attendance state. Existing punches and approved Leave records '
          'will not be deleted.',
          style: _inter(
            AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Cancel',
              style: _inter(
                AppTextStyles.textButton
                    .copyWith(color: AppColors.textSecondary),
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Delete',
              style: _inter(
                AppTextStyles.textButton.copyWith(color: AppColors.error),
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.removeSelectedAttendanceAdjustment();
    }
  }

  Future<void> _confirmDeletePunch(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          'Delete Punch?',
          style: _inter(
            AppTextStyles.cardTitle.copyWith(color: AppColors.employeeInk),
          ),
        ),
        content: Text(
          'Are you sure you want to delete this punch?',
          style: _inter(
            AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Cancel',
              style: _inter(
                AppTextStyles.textButton
                    .copyWith(color: AppColors.textSecondary),
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Delete',
              style: _inter(
                AppTextStyles.textButton.copyWith(color: AppColors.error),
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      controller.reportPunchDeletionUnavailable();
    }
  }

  // ───────────────────────── Helpers ─────────────────────────

  Widget _panel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.employeeCardBorder),
      ),
      child: child,
    );
  }

  Widget _messageBox(
    String message, {
    required Color color,
    required Color background,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: _inter(AppTextStyles.bodySmall.copyWith(color: color)),
      ),
    );
  }

  static Map<String, dynamic>? _readNestedMap(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : null;

  static String? _readText(dynamic value) =>
      value == null || '$value'.trim().isEmpty ? null : '$value';

  static int? _readInt(dynamic value) {
    if (value is int) return value;
    return value == null ? null : int.tryParse('$value');
  }

  static Color _statusColor(String? status) {
    switch (EmployeeInsightsController.statusCategory(status ?? '')) {
      case 'present':
        return AppColors.attendancePresent;
      case 'late':
        return AppColors.calendarWarning;
      case 'absent':
      case 'incomplete':
        return AppColors.attendanceAbsent;
      case 'leave':
        return AppColors.attendanceLeave;
      case 'sandwich_leave':
        return AppColors.calendarLegendSandwichLeave;
      case 'half_day':
        return AppColors.calendarLegendHalfDay;
      case 'week_off':
        return AppColors.attendanceWeekOff;
      case 'holiday':
        return AppColors.calendarLegendHoliday;
      case 'punch_error':
        return AppColors.calendarWarning;
      default:
        return AppColors.primaryBlue;
    }
  }
}

// ───────────────────────── Quick Actions sheet ─────────────────────────

class _QuickActionsSheet extends StatefulWidget {
  const _QuickActionsSheet({required this.controller});

  final EmployeeInsightsController controller;

  @override
  State<_QuickActionsSheet> createState() => _QuickActionsSheetState();
}

class _QuickActionsSheetState extends State<_QuickActionsSheet> {
  String? _selectedCode;
  bool _isSubmitting = false;
  final _leaveTypeController = TextEditingController();
  final _leaveReasonController = TextEditingController();
  String _leaveDuration = 'FULL_DAY';

  @override
  void dispose() {
    _leaveTypeController.dispose();
    _leaveReasonController.dispose();
    super.dispose();
  }

  void _select(String code) {
    if (!widget.controller.canEditSelectedDate || _isSubmitting) return;
    setState(() => _selectedCode = code);
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = widget.controller.canEditSelectedDate;
    final selectedDate = widget.controller.selectedDate.value;
    final leaveDate = selectedDate == null
        ? null
        : DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
    final hasApprovedLeave = leaveDate != null &&
        widget.controller.approvedLeaveDates.contains(leaveDate);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .8,
      minChildSize: .45,
      maxChildSize: .95,
      builder: (context, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 16, 8),
            child: Column(
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderStrong,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.insightBasicBackground,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.bolt_rounded,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Quick Actions',
                            style: _inter(
                              AppTextStyles.cardTitle.copyWith(
                                color: AppColors.employeeInk,
                                fontWeight: AppTextStyles.weightBold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Pick an action to apply',
                            style: _inter(
                              AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.surfaceMuted,
                        foregroundColor: AppColors.employeeInk,
                        shape: const CircleBorder(),
                        minimumSize: const Size(44, 44),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              children: [
                if (hasApprovedLeave) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warningBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.warning),
                    ),
                    child: Text(
                      'HR-approved Leave remains on record. Saving Full Day '
                      'or Absent changes only the attendance classification; '
                      'Delete restores Leave.',
                      style: _inter(
                        AppTextStyles.bodySmall.copyWith(
                          color: AppColors.warningDark,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                _sectionLabel('ATTENDANCE'),
                const SizedBox(height: 10),
                _OptionTile(
                  icon: Icons.check_circle_outline_rounded,
                  color: AppColors.attendancePresent,
                  title: 'Full Day',
                  selected: _selectedCode == 'FD',
                  onTap: () => _select('FD'),
                ),
                _OptionTile(
                  icon: Icons.brightness_6_rounded,
                  color: AppColors.calendarLegendHalfDay,
                  title: 'Half Day',
                  selected: _selectedCode == 'HD',
                  onTap: () => _select('HD'),
                ),
                _OptionTile(
                  icon: Icons.event_busy_rounded,
                  color: AppColors.attendanceAbsent,
                  title: 'Absent',
                  selected: _selectedCode == 'A',
                  onTap: () => _select('A'),
                ),
                _OptionTile(
                  icon: Icons.event_available_rounded,
                  color: AppColors.attendanceLeave,
                  title: 'Leave',
                  subtitle: 'Mark leave for the selected date',
                  selected: _selectedCode == 'LEAVE',
                  onTap: () => _select('LEAVE'),
                ),
                if (_selectedCode == 'LEAVE') ...[
                  const SizedBox(height: 4),
                  TextField(
                    controller: _leaveTypeController,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'Leave type',
                      hintText: 'For example, Annual',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _leaveReasonController,
                    minLines: 2,
                    maxLines: 3,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      labelText: 'Reason',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    children: [
                      ChoiceChip(
                        label: const Text('Full Day'),
                        selected: _leaveDuration == 'FULL_DAY',
                        onSelected: _isSubmitting
                            ? null
                            : (_) => setState(
                                  () => _leaveDuration = 'FULL_DAY',
                                ),
                      ),
                      ChoiceChip(
                        label: const Text('Half Day'),
                        selected: _leaveDuration == 'HALF_DAY',
                        onSelected: _isSubmitting
                            ? null
                            : (_) => setState(
                                  () => _leaveDuration = 'HALF_DAY',
                                ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                _sectionLabel('OTHER OPTIONS'),
                const SizedBox(height: 10),
                const _OptionTile(
                  icon: Icons.schedule_rounded,
                  color: AppColors.primaryBlue,
                  title: 'Add Working Hours',
                  enabled: false,
                ),
                const _OptionTile(
                  icon: Icons.payments_rounded,
                  color: AppColors.attendancePresent,
                  title: 'Convert To Paid Leave',
                  enabled: false,
                ),
                const _OptionTile(
                  icon: Icons.warning_rounded,
                  color: AppColors.error,
                  title: 'Penalty',
                  enabled: false,
                ),
                if (!canEdit) ...[
                  const SizedBox(height: 8),
                  Text(
                    'This account cannot change attendance for the selected date.',
                    style: _inter(
                      AppTextStyles.bodySmall.copyWith(color: AppColors.error),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _isSubmitting
                            ? null
                            : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          foregroundColor: AppColors.primaryBlue,
                          side: const BorderSide(color: AppColors.primaryBlue),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: _inter(
                            AppTextStyles.button.copyWith(
                              color: AppColors.primaryBlue,
                              fontWeight: AppTextStyles.weightSemiBold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed:
                            _selectedCode == null || !canEdit || _isSubmitting
                                ? null
                                : _submit,
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          backgroundColor: AppColors.primaryBlue,
                          foregroundColor: AppColors.surface,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 19,
                                height: 19,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.surface,
                                ),
                              )
                            : Text(
                                'Save',
                                style: _inter(
                                  AppTextStyles.button.copyWith(
                                    fontWeight: AppTextStyles.weightSemiBold,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final code = _selectedCode;
    if (code == null) return;
    setState(() => _isSubmitting = true);
    final saved = code == 'LEAVE'
        ? await widget.controller.markLeaveForSelectedDate(
            leaveType: _leaveTypeController.text,
            duration: _leaveDuration,
            reason: _leaveReasonController.text,
          )
        : await widget.controller.applyAttendanceAction(code);
    if (!mounted) return;
    if (saved) Navigator.of(context).pop();
    if (!saved && widget.controller.attendanceActionError.value.isNotEmpty) {
      Get.snackbar(
        'Attendance update failed',
        widget.controller.attendanceActionError.value,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
    if (mounted) setState(() => _isSubmitting = false);
  }

  Widget _sectionLabel(String label) => Padding(
        padding: const EdgeInsets.only(left: 2),
        child: Text(
          label,
          style: _inter(
            AppTextStyles.label.copyWith(
              color: AppColors.textSecondary,
              letterSpacing: 1.4,
              fontWeight: AppTextStyles.weightSemiBold,
            ),
          ),
        ),
      );
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.selected = false,
    this.enabled = true,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : .5,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primaryBlue : AppColors.surfaceBorder,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Material(
          color: AppColors.transparent,
          child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(icon, color: color, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: _inter(
                            AppTextStyles.cardTitle.copyWith(
                              color: AppColors.employeeInk,
                              fontWeight: AppTextStyles.weightSemiBold,
                            ),
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: _inter(
                              AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (enabled)
                    Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: selected
                          ? AppColors.primaryBlue
                          : AppColors.borderStrong,
                    )
                  else
                    const Icon(Icons.lock_outline, color: AppColors.muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
