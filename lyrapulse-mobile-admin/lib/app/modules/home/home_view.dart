import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/helpers.dart';
import '../../core/widgets/details_sheet.dart';
import '../../core/widgets/state_views.dart';
import '../../routes/app_routes.dart';
import 'home_controller.dart';
import 'home_widgets.dart';

class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  Future<void> _pickDate() async {
    final ctx = Get.context;
    if (ctx == null) return;
    final d = await showDatePicker(
      context: ctx,
      initialDate: controller.date.value,
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
    );
    if (d != null) controller.setDate(d);
  }

  void _dateSheet() {
    final now = DateTime.now();
    showOptionSheet('Select date', [
      SheetOption('Today', controller.dateLabel == 'Today',
          () => controller.setDate(now)),
      SheetOption('Yesterday', controller.dateLabel == 'Yesterday',
          () => controller.setDate(now.subtract(const Duration(days: 1)))),
      SheetOption('Pick a date...', false, _pickDate),
    ]);
  }

  void _shiftSheet() {
    showOptionSheet('Select shift', [
      SheetOption('All Shifts', controller.selectedShift.value == null,
          () => controller.setShift(null)),
      for (final s in controller.shifts)
        SheetOption(
            textOf(pick(s, ['name', 'title', 'code'], 'Shift ${s['id']}')),
            controller.selectedShift.value?['id'] == s['id'],
            () => controller.setShift(s)),
    ]);
  }

  String _subtitle(int tab, Map<String, dynamic> e) {
    if (tab == 0) {
      final sessions = e['sessions'];
      final latest =
          sessions is List && sessions.isNotEmpty ? sessions.last : null;
      final inTime = latest is Map
          ? pick(Map<String, dynamic>.from(latest), ['check_in_at', 'check_in'])
          : pick(e, ['check_in_at', 'check_in', 'check_in_time', 'in_time']);
      final outTime = latest is Map
          ? pick(
              Map<String, dynamic>.from(latest), ['check_out_at', 'check_out'])
          : pick(
              e, ['check_out_at', 'check_out', 'check_out_time', 'out_time']);
      final status = controller.attendanceStatus(e);
      if (status == 'On Break') {
        return outTime == null
            ? status
            : '$status · Checked out at ${fmtTime(outTime)}';
      }
      return inTime == null ? status : '$status · In since ${fmtTime(inTime)}';
    }
    if (tab == 2) {
      final s = pick(e, ['status', 'attendance_status']);
      return s == null ? 'Time off' : labelOf('$s');
    }
    return textOf(pick(e, ['designation_name', 'designation'], ''));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Obx(() {
          if (controller.loading.value &&
              controller.attendance.isEmpty &&
              controller.employees.isEmpty) {
            return const LoadingView();
          }
          if (controller.error.value != null) {
            return ErrorState(
                message: controller.error.value!, onRetry: controller.load);
          }

          final tab = controller.tab.value;
          final checked = controller.checkedIn.length;
          final notIn = controller.notInYet.length;
          final off = controller.timeOff.length;
          final working = controller.working.length;
          final shown = controller.shown;
          final visibleEmployees = controller.visibleEmployees;

          final counts = [checked, notIn, off];
          final colors = [
            AppColors.primaryBlue,
            AppColors.danger,
            AppColors.secondary,
          ];

          return RefreshIndicator(
            onRefresh: controller.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.pagePadding,
                8,
                AppDimensions.pagePadding,
                AppDimensions.pagePadding,
              ),
              children: [
                // ---- Search + icons ----
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(
                            AppDimensions.inputRadius,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.search,
                                color: AppColors.textSecondary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                onChanged: controller.setSearch,
                                style: AppTextStyles.body
                                    .copyWith(fontSize: AppTextStyles.size14),
                                decoration: InputDecoration(
                                  hintText: 'Search Employees',
                                  hintStyle: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                    fontSize: AppTextStyles.size13,
                                  ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    RoundIconButton(
                        icon: Icons.storefront_outlined,
                        onTap: () => Get.toNamed(Routes.branches)),
                    const SizedBox(width: 8),
                    RoundIconButton(
                        icon: Icons.notifications_none,
                        onTap: () => Get.snackbar(
                            'Notifications', 'No new notifications',
                            snackPosition: SnackPosition.BOTTOM,
                            margin: const EdgeInsets.all(12))),
                  ],
                ),
                const SizedBox(height: 12),

                // ---- Attendance summary ----
                HomeCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const SmallLabel('Attendance'),
                          const Spacer(),
                          Text(controller.headerDate,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                                fontSize: AppTextStyles.size12,
                              )),
                        ],
                      ),
                      const SizedBox(height: 10),
                      IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                                child: StatBlock(
                                    value: working,
                                    label: 'Working',
                                    color: AppColors.primaryBlue)),
                            _vDivider(),
                            Expanded(
                                child: Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: StatBlock(
                                  value: controller.onBreakCount,
                                  label: 'On Break',
                                  color: AppColors.warning),
                            )),
                            _vDivider(),
                            Expanded(
                                child: Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: StatBlock(
                                  value: off,
                                  label: 'Time Off',
                                  color: AppColors.secondary),
                            )),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // ---- Date + Shift filters ----
                Row(
                  children: [
                    Expanded(
                      child: FilterCard(
                        icon: Icons.calendar_today_outlined,
                        iconBg: AppColors.infoSurface,
                        iconColor: AppColors.primaryBlue,
                        label: 'Date',
                        value: controller.dateLabel,
                        onTap: _dateSheet,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilterCard(
                        icon: Icons.access_time,
                        iconBg: AppColors.hover,
                        iconColor: AppColors.textPrimary,
                        label: 'Shift',
                        value: controller.shiftLabel,
                        onTap: _shiftSheet,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // ---- Employees data (donut) ----
                const Padding(
                    padding: EdgeInsets.only(left: 4),
                    child: SmallLabel('Employees data')),
                const SizedBox(height: 8),
                HomeCard(
                  child: Row(
                    children: [
                      DonutChart(
                        values: counts,
                        colors: colors,
                        centerValue: counts[tab],
                        centerLabel: HomeController.tabTitles[tab],
                        centerColor: colors[tab],
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          children: [
                            for (var i = 0; i < 3; i++)
                              LegendRow(
                                color: colors[i],
                                label: HomeController.tabTitles[i],
                                count: counts[i],
                                selected: tab == i,
                                onTap: () => controller.setTab(i),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // ---- List ----
                Row(
                  children: [
                    Expanded(
                      child: Text(HomeController.tabTitles[tab],
                          style: AppTextStyles.title.copyWith(
                            fontSize: AppTextStyles.size18,
                            fontWeight: AppTextStyles.weightSemiBold,
                          )),
                    ),
                    Text('${shown.length} people',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: AppTextStyles.size12,
                        )),
                  ],
                ),
                const SizedBox(height: 8),
                if (shown.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: EmptyState(
                        icon: Icons.people_outline, title: 'No employees here'),
                  )
                else
                  for (final e in visibleEmployees) ...[
                    PersonTile(
                      name: personName(e),
                      code: empCode(e),
                      subtitle: _subtitle(tab, e),
                      worked: tab == 0 ? controller.workedFor(e) : '',
                      late: tab == 0 && controller.isLate(e),
                      onTap: () => showDetailsSheet(personName(e), e),
                    ),
                    const SizedBox(height: 8),
                  ],
                if (shown.length > 5)
                  Center(
                    child: TextButton(
                      onPressed: controller.toggleEmployeeList,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primaryBlue,
                        textStyle: AppTextStyles.body.copyWith(
                          fontWeight: AppTextStyles.weightSemiBold,
                        ),
                      ),
                      child: Center(
                        child: TextButton.icon(
                          onPressed: controller.toggleEmployeeList,
                          style: TextButton.styleFrom(
                            backgroundColor: AppColors.primaryBlue,
                            foregroundColor: AppColors.surface,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 2,
                            shadowColor:
                                AppColors.primaryBlue.withValues(alpha: 0.25),
                          ),
                          icon: Icon(
                            controller.showAllEmployees.value
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.groups_rounded,
                            size: 20,
                            color: AppColors.surface,
                          ),
                          label: Text(
                            controller.showAllEmployees.value
                                ? 'Show Less'
                                : 'View All Employees',
                            style: AppTextStyles.label.copyWith(
                              fontSize: AppTextStyles.size13,
                              fontWeight: AppTextStyles.weightBold,
                              color: AppColors.surface,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _vDivider() => Container(
      width: 1,
      margin: const EdgeInsets.symmetric(vertical: 3),
      color: AppColors.border);
}
