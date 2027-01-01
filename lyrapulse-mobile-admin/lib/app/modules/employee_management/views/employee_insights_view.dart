import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../controllers/employee_insights_controller.dart';

class EmployeeInsightsView extends GetView<EmployeeInsightsController> {
  const EmployeeInsightsView({super.key});

  static const bg = AppColors.employeeBackground;
  static const ink = AppColors.employeeInk;

  static TextStyle _inter(TextStyle style) =>
      GoogleFonts.inter(textStyle: style);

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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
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
                        style: _inter(
                          AppTextStyles.screenTitle.copyWith(color: ink),
                        ),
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
                    style: _inter(
                      AppTextStyles.body.copyWith(
                        color: AppColors.textSecondary,
                      ),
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
                const SizedBox(height: 18),
                if (controller.isLoading.value)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                _calendarCard(context, month),
                if (counts.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  // _summaryCards(counts),
                ],
                const SizedBox(height: 28),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 12),
                  child: Text(
                    'MORE DETAILS',
                    style: _inter(
                      AppTextStyles.label.copyWith(
                        color: AppColors.textSecondary,
                        letterSpacing: 1.2,
                      ),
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

  // ───────────────────────── Calendar ─────────────────────────

  Widget _calendarCard(BuildContext context, DateTime month) {
    final firstWeekday = DateTime(month.year, month.month, 1).weekday - 1;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final totalCells = ((firstWeekday + daysInMonth + 6) ~/ 7) * 7;
    const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    final monthIsEmpty = !controller.hasCalendarDataForSelectedMonth();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.calendarBorder),
        boxShadow: [
          BoxShadow(
            color: ink.withValues(alpha: .06),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              _monthButton(
                Icons.chevron_left_rounded,
                'Previous month',
                controller.previousMonth,
              ),
              Expanded(
                child: Center(
                  child: Text(
                    DateFormat('MMMM yyyy').format(month),
                    style: _inter(
                      AppTextStyles.sectionHeading.copyWith(
                        color: ink,
                        fontWeight: AppTextStyles.weightBold,
                      ),
                    ),
                  ),
                ),
              ),
              _monthButton(
                Icons.chevron_right_rounded,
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
                        style: _inter(
                          AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: AppTextStyles.size11,
                            fontWeight: AppTextStyles.weightSemiBold,
                            letterSpacing: .6,
                          ),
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
              crossAxisSpacing: 5,
              mainAxisSpacing: 6,
              childAspectRatio: 1,
            ),
            itemBuilder: (context, index) {
              final day = index - firstWeekday + 1;
              if (day < 1 || day > daysInMonth) {
                return const SizedBox.shrink();
              }
              final date = DateTime(month.year, month.month, day);
              final attendance = controller.dayFor(date);
              final category = controller.calendarStatusCategoryForDate(date);
              final attendanceIssue =
                  controller.attendanceIssueForDay(attendance);
              final hasLate = controller.hasLateForDay(attendance);
              final hasRecordConflict = category == 'conflict';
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
              final statusLabel = switch (category) {
                'present' => 'Present',
                'absent' => 'Absent',
                'incomplete' => 'Incomplete',
                'leave' => 'Leave',
                'holiday' => 'Holiday',
                'conflict' => 'Conflicting Leave and Holiday records',
                _ => attendance?.status.trim().isNotEmpty == true
                    ? attendance!.status
                    : 'No attendance record',
              };

              final hasFlag =
                  attendanceIssue != null || hasLate || hasRecordConflict;
              // Bottom strip colour: error > late > HR conflict
              final flagColor = attendanceIssue != null
                  ? AppColors.error
                  : hasLate
                      ? AppColors.calendarWarning
                      : AppColors.textSecondary;

              return Semantics(
                button: true,
                label: '${DateFormat('EEE d MMM yyyy').format(date)}, '
                    '$statusLabel${hasLate ? ', Late' : ''}'
                    '${attendanceIssue == null ? '' : ', $attendanceIssue'}',
                child: Material(
                  color: AppColors.transparent,
                  child: InkWell(
                    onTap: () => controller.openRegularization(date),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: category == null
                            ? AppColors.surfaceMuted
                            : statusColor.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(6),
                        border: isSelected
                            ? Border.all(
                                color: AppColors.primaryBlue,
                                width: 2,
                              )
                            : isToday
                                ? Border.all(
                                    color: AppColors.employeePrimary,
                                    width: 2,
                                  )
                                : Border.all(
                                    color: AppColors.calendarEmptyCell,
                                  ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Date number
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '$day',
                                  style: _inter(
                                    AppTextStyles.label.copyWith(
                                      fontSize: AppTextStyles.size15,
                                      fontWeight: isToday
                                          ? AppTextStyles.weightExtraBold
                                          : AppTextStyles.weightSemiBold,
                                      color:
                                          category == null ? ink : statusColor,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Bottom widget with Late / Error symbols
                          if (hasFlag)
                            Container(
                              height: 15,
                              alignment: Alignment.center,
                              color: flagColor.withValues(alpha: .22),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (hasRecordConflict)
                                    const _CalendarFlag(
                                      label: 'HR conflict',
                                      icon: Icons.warning_amber_rounded,
                                      color: AppColors.textSecondary,
                                    ),
                                  if (hasLate)
                                    const _CalendarFlag(
                                      label: 'Late',
                                      icon: Icons.watch_later_rounded,
                                      color: AppColors.calendarWarning,
                                    ),
                                  if ((hasLate || hasRecordConflict) &&
                                      attendanceIssue != null)
                                    const SizedBox(width: 2),
                                  if (attendanceIssue != null)
                                    _CalendarFlag(
                                      label: attendanceIssue,
                                      icon: Icons.warning_amber_rounded,
                                      color: AppColors.error,
                                    ),
                                ],
                              ),
                            ),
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
              'No attendance, leave, or holiday records were returned for this month.',
              textAlign: TextAlign.center,
              style: _inter(
                AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          const Divider(color: AppColors.calendarDivider, height: 1),
          const SizedBox(height: 16),
          const Wrap(
            alignment: WrapAlignment.center,
            spacing: 18,
            runSpacing: 12,
            children: [
              _LegendItem(
                'Today',
                _StatusMark(
                  category: 'today',
                  color: AppColors.employeePrimary,
                ),
              ),
              _LegendItem(
                'Present',
                _StatusMark(
                  category: 'present',
                  color: AppColors.attendancePresent,
                ),
              ),
              _LegendItem(
                'Absent',
                _StatusMark(
                  category: 'absent',
                  color: AppColors.attendanceAbsent,
                ),
              ),
              _LegendItem(
                'Leave',
                _StatusMark(
                  category: 'leave',
                  color: AppColors.employeeCalendarLeave,
                ),
              ),
              _LegendItem(
                'Holiday',
                _StatusMark(
                  category: 'holiday',
                  color: AppColors.employeeCalendarHoliday,
                ),
              ),
              _LegendItem(
                'Late',
                _StatusMark(
                  category: 'late',
                  color: AppColors.calendarWarning,
                ),
              ),
              _LegendItem(
                'Punch Error',
                _StatusMark(
                  category: 'punch_error',
                  color: AppColors.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ───────────────────────── Summary cards ─────────────────────────

  // Widget _summaryCards(Map<String, int> counts) {
  //   final summaries = <(String, String, Color)>[
  //     ('present', 'Present Days', AppColors.attendancePresent),
  //     ('absent', 'Absent Days', AppColors.attendanceAbsent),
  //     ('incomplete', 'Incomplete Days', AppColors.attendanceAbsent),
  //     ('leave', 'Leave Days', AppColors.employeeCalendarLeave),
  //     ('insufficient_hours', 'Insufficient Hours', AppColors.error),
  //     ('late', 'Late Days', AppColors.calendarWarning),
  //     ('punch_error', 'Punch Errors', AppColors.error),
  //     ('holiday', 'Holidays', AppColors.employeeCalendarHoliday),
  //   ];
  //   final available =
  //       summaries.where((summary) => counts.containsKey(summary.$1)).toList();

  //   return LayoutBuilder(
  //     builder: (context, constraints) {
  //       final width = (constraints.maxWidth - 12) / 2;
  //       return Wrap(
  //         spacing: 12,
  //         runSpacing: 12,
  //         children: available
  //             .map(
  //               (summary) => SizedBox(
  //                 width: width,
  //                 child: _summaryCard(
  //                   summary.$1,
  //                   summary.$2,
  //                   '${counts[summary.$1]}',
  //                   summary.$3,
  //                 ),
  //               ),
  //             )
  //             .toList(),
  //       );
  //     },
  //   );
  // }

  Widget _summaryCard(
    String category,
    String title,
    String value,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.calendarCardBorder),
        boxShadow: [
          BoxShadow(
            color: ink.withValues(alpha: .04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Center(
              child: _StatusMark(category: category, color: color, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _inter(
                    AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: _inter(
                    AppTextStyles.sectionHeading.copyWith(
                      color: color,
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

  Widget _monthButton(
    IconData icon,
    String tooltip,
    VoidCallback onTap, {
    bool enabled = true,
  }) {
    return IconButton(
      onPressed: enabled ? onTap : null,
      tooltip: tooltip,
      icon: Icon(icon, size: 26),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.calendarButton,
        foregroundColor: ink,
        shape: const CircleBorder(),
        minimumSize: const Size(42, 42),
        padding: EdgeInsets.zero,
      ),
    );
  }

  // ───────────────────────── More details ─────────────────────────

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
              style: _inter(AppTextStyles.cardTitle.copyWith(color: ink)),
            ),
            const SizedBox(height: 4),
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
    );
  }

  static Color _statusColor(String? category) {
    switch (category) {
      case 'present':
        return AppColors.success;
      case 'late':
        return AppColors.calendarWarning;
      case 'absent':
      case 'incomplete':
        return AppColors.attendanceAbsent;
      case 'leave':
        return AppColors.employeeCalendarLeave;
      case 'holiday':
        return AppColors.employeeCalendarHoliday;
      case 'conflict':
        return AppColors.textSecondary;
      case 'punch_error':
        return AppColors.error;
      default:
        return AppColors.textSecondary;
    }
  }
}

class _CalendarFlag extends StatelessWidget {
  const _CalendarFlag({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        child: Icon(icon, color: color, size: 12),
      );
}

/// Status logo used in the legend and summary cards.
class _StatusMark extends StatelessWidget {
  const _StatusMark({
    required this.category,
    required this.color,
    this.size = 12,
  });

  final String? category;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    switch (category) {
      case 'late':
        return Icon(Icons.watch_later_rounded, color: color, size: size);
      case 'punch_error':
        return Icon(Icons.warning_amber_rounded, color: color, size: size);
      case 'sandwich_leave':
        return Icon(Icons.lunch_dining_outlined, color: color, size: size);
      case 'today':
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 2),
          ),
        );
      default:
        final dot = size * .62;
        return SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Container(
              width: dot,
              height: dot,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
        );
    }
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem(this.label, this.mark);

  final String label;
  final Widget mark;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 16, height: 16, child: Center(child: mark)),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.inter(
            textStyle: AppTextStyles.bodySmall.copyWith(
              color: AppColors.employeeText,
              fontWeight: AppTextStyles.weightMedium,
            ),
          ),
        ),
      ],
    );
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
              style: GoogleFonts.inter(
                textStyle: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.errorDark,
                ),
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: Text(
                'Retry',
                style: GoogleFonts.inter(textStyle: AppTextStyles.textButton),
              ),
            ),
        ],
      ),
    );
  }
}