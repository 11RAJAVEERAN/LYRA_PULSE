import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../controllers/employee_insights_controller.dart';
import '../models/attendance_day_model.dart';

class RegularizationView extends GetView<EmployeeInsightsController> {
  const RegularizationView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.employeeBackground,
      body: SafeArea(
        child: Obx(() {
          final date = controller.selectedDate.value;
          final day = controller.selectedAttendanceDay;
          final details = controller.selectedDayDetails;
          final status = _readText(details['status']) ??
              day?.classificationDisplay ??
              day?.status ??
              'No attendance record';
          final statusColor = _statusColor(status);

          return RefreshIndicator(
            onRefresh: controller.refreshAttendance,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.pagePadding,
                12,
                AppDimensions.pagePadding,
                28,
              ),
              children: [
                _header(context),
                Padding(
                  padding: const EdgeInsets.only(left: 56, top: 2),
                  child: Text(
                    '${controller.employeeName}'
                    '${controller.employeeCode.isEmpty ? '' : ' · Emp ${controller.employeeCode}'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                if (controller.isRegularizationLoading.value)
                  const LinearProgressIndicator(minHeight: 2),
                if (controller.attendanceActionError.value.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _messageBox(
                    controller.attendanceActionError.value,
                    color: AppColors.error,
                    background: AppColors.errorBackground,
                  ),
                ],
                if (controller.attendanceActionMessage.value.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _messageBox(
                    controller.attendanceActionMessage.value,
                    color: AppColors.successDark,
                    background: AppColors.successBackground,
                  ),
                ],
                _dateSelector(context, date),
                const SizedBox(height: 14),
                _statusCard(status, statusColor),
                const SizedBox(height: 14),
                _workingHoursCard(details, day),
                const SizedBox(height: 14),
                _attendanceMoreCard(context),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Your Activity',
                        style: AppTextStyles.sectionHeading.copyWith(
                          color: AppColors.employeeInk,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: controller.isAttendanceActionBusy.value ||
                              !controller.canEditSelectedDate
                          ? null
                          : () => _addPunch(context),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(
                        'Add Punch',
                        style: AppTextStyles.textButton,
                      ),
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
                _activityTimeline(details, day),
                if (!controller.canEditSelectedDate) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Attendance changes are unavailable for this date or '
                    'your account does not have edit permission.',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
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

  Widget _header(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: Get.back,
          tooltip: 'Back to Insights',
          icon: const Icon(Icons.arrow_back),
          color: AppColors.employeeInk,
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            'Regularization',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.screenTitle.copyWith(
              color: AppColors.employeeInk,
            ),
          ),
        ),
        IconButton(
          onPressed: controller.isRegularizationLoading.value
              ? null
              : controller.loadSelectedDate,
          tooltip: 'Refresh selected date',
          icon: controller.isRegularizationLoading.value
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh),
        ),
      ],
    );
  }

  Widget _dateSelector(BuildContext context, DateTime? date) {
    if (date == null) {
      return _panel(
        child: Text(
          'No attendance date was selected.',
          style: AppTextStyles.body.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      );
    }
    final now = DateTime.now();
    final selectedDay = DateTime(date.year, date.month, date.day);
    final today = DateTime(now.year, now.month, now.day);
    final isToday = selectedDay == today;
    final isTodayOrFuture = !selectedDay.isBefore(today);
    return _panel(
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous date',
            onPressed: () => controller.selectRegularizationDate(
              date.subtract(const Duration(days: 1)),
            ),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final today = DateTime.now();
                final selected = await showDatePicker(
                  context: context,
                  initialDate: date.isAfter(today)
                      ? DateTime(today.year, today.month, today.day)
                      : date,
                  firstDate: DateTime(1900),
                  lastDate: DateTime(today.year, today.month, today.day),
                );
                if (selected != null) {
                  await controller.selectRegularizationDate(selected);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  children: [
                    Text(
                      isToday ? 'Today' : 'Selected Date',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat('EEE, d MMM yyyy').format(date),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.cardTitle.copyWith(
                        color: AppColors.employeeInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next date',
            onPressed: isTodayOrFuture
                ? null
                : () => controller.selectRegularizationDate(
                      date.add(const Duration(days: 1)),
                    ),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  Widget _statusCard(String status, Color color) {
    return _panel(
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(Icons.fact_check_outlined, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Attendance Status',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  status.isEmpty ? 'No attendance record' : status,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.cardTitle.copyWith(color: color),
                ),
              ],
            ),
          ),
          if (controller.attendanceLog.value?['can_edit'] == true &&
              controller.selectedAttendanceDay?.editable == true)
            const Icon(Icons.verified_user_outlined, color: AppColors.muted),
        ],
      ),
    );
  }

  Widget _workingHoursCard(
    Map<String, dynamic> details,
    AttendanceDayModel? day,
  ) {
    final workingSeconds =
        _readInt(details['working_seconds']) ?? day?.workingSeconds;
    final breakSeconds =
        _readInt(details['break_seconds']) ?? day?.breakSeconds;
    final workDisplay =
        _readText(details['working_hours_display']) ?? day?.workingHoursDisplay;
    final breakDisplay =
        _readText(details['break_hours_display']) ?? day?.breakHoursDisplay;

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                color: AppColors.primaryBlue,
              ),
              const SizedBox(width: 9),
              Text(
                'Working Hours',
                style: AppTextStyles.sectionHeading.copyWith(
                  color: AppColors.employeeInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (workingSeconds != null)
            Row(
              children: [
                _durationPart(
                  'Hours',
                  '${workingSeconds ~/ 3600}',
                ),
                _durationPart(
                  'Minutes',
                  '${(workingSeconds % 3600) ~/ 60}',
                ),
                _durationPart(
                  'Seconds',
                  '${workingSeconds % 60}',
                ),
              ],
            )
          else
            Text(
              workDisplay ?? 'Working hours not available',
              style: AppTextStyles.title.copyWith(
                color: AppColors.employeeInk,
              ),
            ),
          const Divider(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Break Duration',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Text(
                breakSeconds == null
                    ? breakDisplay ?? 'Not available'
                    : _formatDuration(breakSeconds),
                style: AppTextStyles.label.copyWith(
                  color: AppColors.employeeInk,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _durationPart(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: AppTextStyles.sectionHeading.copyWith(
              color: AppColors.primaryBlue,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _attendanceMoreCard(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => _showQuickActions(context),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.employeeCardBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.insightBasicBackground,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.more_time_rounded,
                  color: AppColors.primaryBlue,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Attendance & More',
                      style: AppTextStyles.cardTitle.copyWith(
                        color: AppColors.employeeInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Regularization quick actions',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: AppColors.calendarIconMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _activityTimeline(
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
    if (sessions.isEmpty) {
      return _panel(
        child: Text(
          'No punch activity was returned for this date.',
          style: AppTextStyles.body.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      );
    }
    return _panel(
      child: Column(
        children: [
          for (var index = 0; index < sessions.length; index++)
            _sessionTimelineItem(
              sessions[index],
              index == sessions.length - 1,
            ),
        ],
      ),
    );
  }

  Widget _sessionTimelineItem(
    Map<String, dynamic> session,
    bool isLast,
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
                      label: 'Punch In',
                      time: checkInAt,
                      color: AppColors.successDark,
                      icon: Icons.login_rounded,
                    ),
                  if (checkOutAt != null) ...[
                    if (checkInAt != null) const SizedBox(height: 12),
                    _punchRow(
                      label: 'Punch Out',
                      time: checkOutAt,
                      color: AppColors.error,
                      icon: Icons.logout_rounded,
                    ),
                  ],
                  if (source != null || location != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      [
                        if (source != null) 'Method: $source',
                        if (location != null) 'Location: $location',
                      ].join(' · '),
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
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
    required String label,
    required String time,
    required Color color,
    required IconData icon,
  }) {
    final parsed = DateTime.tryParse(time);
    final formattedTime =
        parsed == null ? time : DateFormat.jm().format(parsed.toLocal());
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label, style: AppTextStyles.body.copyWith(color: color)),
        ),
        Text(
          formattedTime,
          style: AppTextStyles.label.copyWith(color: AppColors.employeeInk),
        ),
      ],
    );
  }

  Future<void> _addPunch(BuildContext context) async {
    final initialTime = TimeOfDay.now();
    final time = await showTimePicker(
      context: context,
      initialTime: initialTime,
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _QuickActionsSheet(controller: controller),
    );
  }

  Widget _panel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: AppTextStyles.bodySmall.copyWith(color: color),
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

  static String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainder = seconds % 60;
    return '${hours}h ${minutes}m ${remainder}s';
  }

  static Color _statusColor(String? status) {
    switch (EmployeeInsightsController.statusCategory(status ?? '')) {
      case 'present':
        return AppColors.attendancePresent;
      case 'late':
        return AppColors.calendarWarning;
      case 'absent':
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
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }
}

class _QuickActionsSheet extends StatefulWidget {
  const _QuickActionsSheet({required this.controller});

  final EmployeeInsightsController controller;

  @override
  State<_QuickActionsSheet> createState() => _QuickActionsSheetState();
}

class _QuickActionsSheetState extends State<_QuickActionsSheet> {
  String? _selectedCode;
  bool _isSubmitting = false;

  @override
  Widget build(BuildContext context) {
    final canEdit = widget.controller.canEditSelectedDate;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .78,
      minChildSize: .45,
      maxChildSize: .95,
      builder: (context, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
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
                const SizedBox(height: 16),
                Text(
                  'Quick Actions',
                  style: AppTextStyles.sectionHeading.copyWith(
                    color: AppColors.employeeInk,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pick an action to apply.',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              children: [
                _sectionLabel('ATTENDANCE'),
                const SizedBox(height: 8),
                RadioGroup<String>(
                  groupValue: _selectedCode,
                  onChanged: canEdit && !_isSubmitting
                      ? (value) => setState(() => _selectedCode = value)
                      : (_) {},
                  child: const Column(
                    children: [
                      _ActionChoice(
                        code: 'FD',
                        title: 'Full Day',
                        subtitle: 'Mark this date as a full attendance day.',
                        icon: Icons.check_circle_outline,
                        color: AppColors.attendancePresent,
                      ),
                      _ActionChoice(
                        code: 'HD',
                        title: 'Half Day',
                        subtitle: 'Mark this date as a half day.',
                        icon: Icons.timelapse_rounded,
                        color: AppColors.calendarLegendHalfDay,
                      ),
                      _ActionChoice(
                        code: 'A',
                        title: 'Absent',
                        subtitle: 'Mark this date as absent.',
                        icon: Icons.cancel_outlined,
                        color: AppColors.attendanceAbsent,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _sectionLabel('OTHER OPTIONS'),
                const SizedBox(height: 8),
                const _UnavailableAction(
                  title: 'Add Working Hours',
                  subtitle: 'No manual working-hours adjustment API.',
                  icon: Icons.more_time,
                ),
                const _UnavailableAction(
                  title: 'Convert To Paid Leave',
                  subtitle: 'No employee paid-leave conversion API.',
                  icon: Icons.beach_access_outlined,
                ),
                const _UnavailableAction(
                  title: 'Penalty',
                  subtitle: 'No penalty API is available.',
                  icon: Icons.warning_amber_rounded,
                ),
                if (!canEdit) ...[
                  const SizedBox(height: 8),
                  Text(
                    'This account cannot change attendance for the selected date.',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        foregroundColor: AppColors.primaryBlue,
                        side: const BorderSide(color: AppColors.primaryBlue),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: AppTextStyles.button.copyWith(
                          color: AppColors.primaryBlue,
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
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: AppColors.surface,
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
                          : Text('Done', style: AppTextStyles.button),
                    ),
                  ),
                ],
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
    final saved = await widget.controller.applyAttendanceAction(code);
    if (!mounted) return;
    if (saved) Navigator.of(context).pop();
    if (!saved && widget.controller.attendanceActionError.value.isNotEmpty) {
      Get.snackbar(
        'Attendance update failed',
        widget.controller.attendanceActionError.value,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
    setState(() => _isSubmitting = false);
  }

  Widget _sectionLabel(String label) => Text(
        label,
        style: AppTextStyles.label.copyWith(
          color: AppColors.textSecondary,
          letterSpacing: 1,
        ),
      );
}

class _ActionChoice extends StatelessWidget {
  const _ActionChoice({
    required this.code,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final String code;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final selected = RadioGroup.maybeOf<String>(context)?.groupValue == code;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? AppColors.primaryBlue : AppColors.surfaceBorder,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: RadioListTile<String>(
        value: code,
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        title: Text(title, style: AppTextStyles.cardTitle),
        subtitle: Text(
          subtitle,
          style: AppTextStyles.bodySmall.copyWith(height: 1.35),
        ),
        secondary: Icon(icon, color: color),
      ),
    );
  }
}

class _UnavailableAction extends StatelessWidget {
  const _UnavailableAction({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: AppColors.surfaceMuted,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.surfaceBorder),
      ),
      child: ListTile(
        enabled: false,
        leading: Icon(icon, color: AppColors.muted),
        title: Text(
          title,
          style: AppTextStyles.cardTitle.copyWith(color: AppColors.muted),
        ),
        subtitle: Text(
          subtitle,
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.muted),
        ),
        trailing: const Icon(Icons.lock_outline, color: AppColors.muted),
      ),
    );
  }
}
