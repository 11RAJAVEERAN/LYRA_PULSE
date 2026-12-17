import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../controllers/employee_insights_controller.dart';

class EmployeeInsightsView extends GetView<EmployeeInsightsController> {
  const EmployeeInsightsView({super.key});

  static const bg = AppColors.employeeBackground;
  static const ink = AppColors.employeeInk;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Obx(() {
          if (controller.isLoading.value &&
              controller.attendanceDays.isEmpty &&
              controller.employeeDetails.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          final month = controller.selectedMonth.value;
          final counts = controller.selectedMonthStatusCounts;
          return RefreshIndicator(
            onRefresh: controller.refreshAttendance,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: Get.back,
                      tooltip: 'Back to employee list',
                      icon: const Icon(Icons.arrow_back),
                      color: ink,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Insights',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.screenTitle.copyWith(color: ink),
                      ),
                    ),
                    IconButton(
                      onPressed: controller.isRefreshing.value
                          ? null
                          : controller.refreshAttendance,
                      tooltip: 'Refresh attendance',
                      icon: controller.isRefreshing.value
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.refresh),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 56),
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
                if (controller.errorMessage.value.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _ErrorNotice(
                    message: controller.errorMessage.value,
                    onRetry: controller.isRefreshing.value
                        ? null
                        : controller.loadInsights,
                  ),
                ],
                const SizedBox(height: 20),
                if (controller.isLoading.value)
                  const LinearProgressIndicator(minHeight: 2),
                _calendarCard(context, month),
                if (counts.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _summaryCards(counts),
                ],
                const SizedBox(height: 28),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 12),
                  child: Text(
                    'MORE DETAILS',
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.textSecondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                _moreDetailsGrid(),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _calendarCard(BuildContext context, DateTime month) {
    final firstWeekday = DateTime(month.year, month.month, 1).weekday - 1;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final totalCells = ((firstWeekday + daysInMonth + 6) ~/ 7) * 7;
    const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    final monthIsEmpty = controller.selectedMonthDays.isEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.calendarBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _monthButton(
                Icons.chevron_left,
                'Previous month',
                controller.previousMonth,
              ),
              Expanded(
                child: Center(
                  child: Text(
                    DateFormat('MMMM yyyy').format(month),
                    style: AppTextStyles.sectionHeading.copyWith(color: ink),
                  ),
                ),
              ),
              _monthButton(
                Icons.chevron_right,
                'Next month',
                controller.nextMonth,
                enabled: controller.canGoToNextMonth,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: weekdays
                .map(
                  (day) => Expanded(
                    child: Center(
                      child: Text(
                        day,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                          letterSpacing: .4,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 4,
              mainAxisSpacing: 6,
              childAspectRatio: .82,
            ),
            itemBuilder: (context, index) {
              final day = index - firstWeekday + 1;
              if (day < 1 || day > daysInMonth) {
                return const SizedBox.shrink();
              }
              final date = DateTime(month.year, month.month, day);
              final attendance = controller.dayFor(date);
              final category = attendance == null
                  ? null
                  : EmployeeInsightsController.statusCategory(
                      attendance.status,
                    );
              final statusColor = _statusColor(category);
              final today = DateTime.now();
              final isToday = today.year == date.year &&
                  today.month == date.month &&
                  today.day == date.day;
              final selected = controller.selectedDate.value;
              final isSelected = selected != null &&
                  selected.year == date.year &&
                  selected.month == date.month &&
                  selected.day == date.day;
              final statusLabel = attendance?.status.trim().isNotEmpty == true
                  ? attendance!.status
                  : 'No attendance record';

              return Semantics(
                button: true,
                label: '${DateFormat('EEE d MMM yyyy').format(date)}, '
                    '$statusLabel',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => controller.openRegularization(date),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: category == null
                            ? AppColors.surfaceMuted
                            : statusColor.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(10),
                        border: isSelected
                            ? Border.all(
                                color: AppColors.primaryBlue,
                                width: 2,
                              )
                            : isToday
                                ? Border.all(
                                    color: AppColors.employeePrimary,
                                    width: 1.5,
                                  )
                                : Border.all(
                                    color: AppColors.calendarEmptyCell),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$day',
                            style: AppTextStyles.label.copyWith(
                              color: category == null ? ink : statusColor,
                            ),
                          ),
                          if (attendance?.status.trim().isNotEmpty == true) ...[
                            const SizedBox(height: 3),
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          if (monthIsEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'No attendance records were returned for this month.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Divider(color: AppColors.calendarDivider, height: 1),
          const SizedBox(height: 14),
          const Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              _LegendDot('Today', AppColors.employeePrimary, outlined: true),
              _LegendDot('Present', AppColors.attendancePresent),
              _LegendDot('Absent', AppColors.attendanceAbsent),
              _LegendDot('On Leave', AppColors.attendanceLeave),
              _LegendDot('Half Day', AppColors.calendarLegendHalfDay),
              _LegendDot('Week Off', AppColors.attendanceWeekOff),
              _LegendDot('Holiday', AppColors.calendarLegendHoliday),
              _LegendDot('Late', AppColors.calendarWarning),
              _LegendDot('Punch Error', AppColors.error),
              _LegendDot(
                'Sandwich Leave',
                AppColors.calendarLegendSandwichLeave,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryCards(Map<String, int> counts) {
    const summaries = [
      ('present', 'Present Days', AppColors.attendancePresent),
      ('absent', 'Absent Days', AppColors.attendanceAbsent),
      ('leave', 'Leave Days', AppColors.attendanceLeave),
    ];
    final available =
        summaries.where((summary) => counts.containsKey(summary.$1)).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: available
              .map(
                (summary) => SizedBox(
                  width: width,
                  child: _summaryCard(
                    summary.$2,
                    '${counts[summary.$1]}',
                    summary.$3,
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _summaryCard(String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.calendarCardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTextStyles.sectionHeading.copyWith(color: color),
          ),
        ],
      ),
    );
  }

  Widget _monthButton(
    IconData icon,
    String tooltip,
    VoidCallback onTap, {
    bool enabled = true,
  }) {
    return IconButton(
      onPressed: enabled ? onTap : null,
      tooltip: tooltip,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.calendarButton,
        foregroundColor: ink,
        minimumSize: const Size(40, 40),
        padding: EdgeInsets.zero,
      ),
    );
  }

  Widget _moreDetailsGrid() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.12,
      children: [
        _detailCard(
          Icons.person_outline,
          'Basic Details',
          'Profile & contact',
          AppColors.insightBasicBackground,
          AppColors.insightBasicIcon,
          () => controller.openMoreDetail('basic'),
        ),
        _detailCard(
          Icons.beach_access_outlined,
          'Manage Leave',
          'Apply & balance',
          AppColors.insightLeaveBackground,
          AppColors.insightLeaveIcon,
          () => controller.openMoreDetail('leave'),
        ),
        _detailCard(
          Icons.person_add_alt_1,
          'Manage Shift',
          'Roster & swap',
          AppColors.insightShiftBackground,
          AppColors.insightShiftIcon,
          () => controller.openMoreDetail('shift'),
        ),
        _detailCard(
          Icons.request_quote_outlined,
          'Salary Slip',
          'Monthly payslips',
          AppColors.insightSalaryBackground,
          AppColors.insightSalaryIcon,
          () => controller.openMoreDetail('salary'),
        ),
      ],
    );
  }

  Widget _detailCard(
    IconData icon,
    String title,
    String subtitle,
    Color cardColor,
    Color iconColor,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.calendarCardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: iconColor, size: 25),
                ),
                const Spacer(),
                const Icon(
                  Icons.chevron_right,
                  color: AppColors.calendarIconMuted,
                ),
              ],
            ),
            const Spacer(),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.cardTitle.copyWith(color: ink),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Color _statusColor(String? category) {
    switch (category) {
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
      case 'holiday':
        return AppColors.calendarLegendHoliday;
      case 'week_off':
        return AppColors.attendanceWeekOff;
      case 'half_day':
        return AppColors.calendarLegendHalfDay;
      case 'punch_error':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }
}

class _ErrorNotice extends StatelessWidget {
  const _ErrorNotice({required this.message, required this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorBackground,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.errorDark,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: Text('Retry', style: AppTextStyles.textButton),
            ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot(this.label, this.color, {this.outlined = false});

  final String label;
  final Color color;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: outlined ? AppColors.surface : color,
            border: outlined ? Border.all(color: color, width: 1.5) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.employeeText,
          ),
        ),
      ],
    );
  }
}
