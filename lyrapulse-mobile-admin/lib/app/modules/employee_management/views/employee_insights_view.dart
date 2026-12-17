import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/employee_insights_controller.dart';
import '../models/attendance_day_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

class EmployeeInsightsView extends GetView<EmployeeInsightsController> {
  const EmployeeInsightsView({super.key});

  static const bg = AppColors.employeeBackground;
  static const ink = AppColors.employeeInk;
  static const muted = AppColors.employeeMutedText;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Obx(() {
          final emp = controller.employee.value;
          final month = controller.selectedMonth.value;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Row(children: [
                IconButton(onPressed: Get.back, icon: const Icon(Icons.arrow_back, size: 27)),
                const SizedBox(width: 8),
                const Text('Insights', style: TextStyle(fontSize: AppTextStyles.size26, fontWeight: FontWeight.w800, color: ink)),
              ]),
              Padding(
                padding: const EdgeInsets.only(left: 58),
                child: Text(
                  '${emp?.name ?? 'Employee'}  ·  Emp ${emp?.employeeCode ?? ''}',
                  style: const TextStyle(fontSize: AppTextStyles.size15, color: AppColors.employeeSecondaryText),
                ),
              ),
              const SizedBox(height: 25),
              if (controller.isLoading.value)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
              if (controller.errorMessage.value.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(controller.errorMessage.value, style: const TextStyle(color: AppColors.error)),
                ),
              _calendarCard(month),
              const SizedBox(height: 30),
              const Padding(
                padding: EdgeInsets.only(left: 8, bottom: 14),
                child: Text('MORE DETAILS', style: TextStyle(color: muted, letterSpacing: 1.4, fontSize: AppTextStyles.size14)),
              ),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 1.12,
                children: [
                  _detailCard(Icons.person_outline, 'Basic Details', 'Profile & contact', AppColors.insightBasicBackground, AppColors.insightBasicIcon, () => controller.openMoreDetail('basic')),
                  _detailCard(Icons.beach_access_outlined, 'Manage Leave', 'Apply & balance', AppColors.insightLeaveBackground, AppColors.insightLeaveIcon, () => controller.openMoreDetail('leave')),
                  _detailCard(Icons.person_add_alt_1, 'Manage Shift', 'Roster & swap', AppColors.insightShiftBackground, AppColors.insightShiftIcon, () => controller.openMoreDetail('shift')),
                  _detailCard(Icons.request_quote_outlined, 'Salary Slip', 'Monthly payslips', AppColors.insightSalaryBackground, AppColors.insightSalaryIcon, () => controller.openMoreDetail('salary')),
                  _detailCard(Icons.post_add, 'Loan & Advance', 'Requests', AppColors.insightLoanBackground, AppColors.insightLoanIcon, () => controller.openMoreDetail('loan')),
                  _detailCard(Icons.volunteer_activism_outlined, 'Arrears', 'Pending dues', AppColors.insightArrearsBackground, AppColors.insightArrearsIcon, () => controller.openMoreDetail('arrears')),
                  _detailCard(Icons.folder_open_outlined, 'Document Library', 'Files & proofs', AppColors.insightDocumentsBackground, AppColors.insightDocumentsIcon, () => controller.openMoreDetail('documents')),
                  _detailCard(Icons.shield_outlined, 'Perk & Penalties', 'Rewards', AppColors.insightPerksBackground, AppColors.insightPerksIcon, () => controller.openMoreDetail('perks')),
                  _detailCard(Icons.location_on_outlined, 'Employee Track', 'Live location', AppColors.insightTrackBackground, AppColors.insightTrackIcon, () => controller.openMoreDetail('track')),
                ],
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _calendarCard(DateTime month) {
    final firstWeekday = DateTime(month.year, month.month, 1).weekday - 1;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final totalCells = ((firstWeekday + daysInMonth + 6) ~/ 7) * 7;
    const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(26), border: Border.all(color: AppColors.calendarBorder)),
      child: Column(children: [
        Row(children: [
          _monthButton(Icons.chevron_left, controller.previousMonth),
          Expanded(child: Center(child: Text(_monthName(month.month) + ' ${month.year}', style: const TextStyle(fontSize: AppTextStyles.size19, fontWeight: FontWeight.w800, color: ink)))),
          _monthButton(Icons.chevron_right, controller.nextMonth),
        ]),
        const SizedBox(height: 22),
        Row(children: weekdays.map((d) => Expanded(child: Center(child: Text(d, style: const TextStyle(color: muted, fontSize: AppTextStyles.size11, letterSpacing: .6))))).toList()),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: totalCells,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, crossAxisSpacing: 6, mainAxisSpacing: 7, childAspectRatio: .91),
          itemBuilder: (context, index) {
            final day = index - firstWeekday + 1;
            if (day < 1 || day > daysInMonth) return const SizedBox.shrink();
            final date = DateTime(month.year, month.month, day);
            final item = controller.dayFor(date);
            final color = _statusColor(item?.status);
            final today = DateTime.now();
            final isToday = today.year == date.year && today.month == date.month && today.day == date.day;
            return Container(
              decoration: BoxDecoration(
                color: item == null ? AppColors.calendarEmptyCell : color.withOpacity(.16),
                borderRadius: BorderRadius.circular(11),
                border: isToday ? Border.all(color: AppColors.employeePrimary, width: 1.7) : null,
              ),
              child: Stack(children: [
                Center(child: Text('$day', style: TextStyle(fontSize: AppTextStyles.size15, color: item == null ? AppColors.calendarEmptyText : color, fontWeight: FontWeight.w600))),
                if (item != null && _hasWarning(item.status))
                  const Positioned(bottom: 3, left: 0, right: 0, child: Icon(Icons.warning_amber_rounded, size: 11, color: AppColors.calendarWarning)),
              ]),
            );
          },
        ),
        const SizedBox(height: 18),
        const Divider(color: AppColors.calendarDivider),
        const SizedBox(height: 14),
        const Wrap(
          alignment: WrapAlignment.center,
          spacing: 17,
          runSpacing: 12,
          children: [
            _LegendDot('Today', AppColors.employeePrimary, outlined: true),
            _LegendDot('Present', AppColors.calendarLegendPresent),
            _LegendDot('Absent', AppColors.calendarLegendAbsent),
            _LegendDot('On Leave', AppColors.calendarLegendLeave),
            _LegendDot('Half Day', AppColors.calendarLegendHalfDay),
            _LegendDot('Week Off', AppColors.calendarLegendWeekOff),
            _LegendDot('Holiday', AppColors.calendarLegendHoliday),
            _LegendDot('Late', AppColors.calendarWarning),
            _LegendDot('Punch Error', AppColors.calendarWarning, warning: true),
            _LegendDot('Sandwich Leave', AppColors.calendarLegendSandwichLeave),
          ],
        ),
      ]),
    );
  }

  Widget _monthButton(IconData icon, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(30),
    child: Container(width: 42, height: 42, decoration: const BoxDecoration(color: AppColors.calendarButton, shape: BoxShape.circle), child: Icon(icon, color: ink)),
  );

  Widget _detailCard(IconData icon, String title, String subtitle, Color bg, Color iconColor, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: AppColors.calendarCardBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 54, height: 54, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(15)), child: Icon(icon, color: iconColor, size: 27)),
            const Spacer(),
            const Icon(Icons.chevron_right, color: AppColors.calendarIconMuted, size: 24),
          ]),
          const Spacer(),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppTextStyles.size15, fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 5),
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppTextStyles.size12, color: muted)),
        ]),
      ),
    );
  }

  static Color _statusColor(String? status) {
    final s = (status ?? '').toLowerCase();
    if (s.contains('present') || s.contains('late')) return AppColors.attendancePresent;
    if (s.contains('absent')) return AppColors.attendanceAbsent;
    if (s.contains('leave')) return AppColors.attendanceLeave;
    if (s.contains('half')) return AppColors.attendanceHalfDay;
    if (s.contains('holiday')) return AppColors.calendarLegendHoliday;
    if (s.contains('week')) return AppColors.attendanceWeekOff;
    return AppColors.employeePrimary;
  }

  static bool _hasWarning(String status) {
    final s = status.toLowerCase();
    return s.contains('late') || s.contains('punch error');
  }

  static String _monthName(int month) => const [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ][month - 1];
}

class _LegendDot extends StatelessWidget {
  const _LegendDot(this.label, this.color, {this.outlined = false, this.warning = false});
  final String label;
  final Color color;
  final bool outlined;
  final bool warning;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    if (warning)
      Icon(Icons.warning_amber_rounded, size: 14, color: color)
    else
      Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: outlined ? AppColors.surface : color, border: outlined ? Border.all(color: color, width: 1.8) : null)),
    const SizedBox(width: 6),
    Text(label, style: const TextStyle(fontSize: AppTextStyles.size12, color: AppColors.employeeText)),
  ]);
}
