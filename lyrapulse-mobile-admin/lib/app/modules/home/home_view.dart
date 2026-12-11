import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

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
      final t = pick(e, ['check_in', 'check_in_time', 'in_time']);
      return t == null ? '' : 'In since ${fmtTime(t)}';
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
      backgroundColor: HomeColors.bg,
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

          final counts = [checked, notIn, off];
          final colors = [HomeColors.blue, HomeColors.coral, HomeColors.purple];

          return RefreshIndicator(
            onRefresh: controller.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                // ---- Search + icons ----
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 56,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22)),
                        child: Row(
                          children: [
                            const Icon(Icons.search, color: HomeColors.label),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                onChanged: (v) => controller.search.value = v,
                                style: GoogleFonts.inter(fontSize: 16),
                                decoration: InputDecoration(
                                  hintText: 'Search Employees',
                                  hintStyle: GoogleFonts.inter(
                                      color: HomeColors.label, fontSize: 17),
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
                    const SizedBox(width: 12),
                    RoundIconButton(
                        icon: Icons.storefront_outlined,
                        onTap: () => Get.toNamed(Routes.branches)),
                    const SizedBox(width: 12),
                    RoundIconButton(
                        icon: Icons.notifications_none,
                        onTap: () => Get.snackbar(
                            'Notifications', 'No new notifications',
                            snackPosition: SnackPosition.BOTTOM,
                            margin: const EdgeInsets.all(12))),
                  ],
                ),
                const SizedBox(height: 16),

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
                              style: GoogleFonts.inter(
                                  color: HomeColors.label, fontSize: 14.5)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                                child: StatBlock(
                                    value: working,
                                    label: 'Working',
                                    color: HomeColors.blue)),
                            _vDivider(),
                            Expanded(
                                child: Padding(
                              padding: const EdgeInsets.only(left: 16),
                              child: StatBlock(
                                  value: controller.onBreakCount,
                                  label: 'On Break',
                                  color: HomeColors.orange),
                            )),
                            _vDivider(),
                            Expanded(
                                child: Padding(
                              padding: const EdgeInsets.only(left: 16),
                              child: StatBlock(
                                  value: off,
                                  label: 'Time Off',
                                  color: HomeColors.purple),
                            )),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // ---- Date + Shift filters ----
                Row(
                  children: [
                    Expanded(
                      child: FilterCard(
                        icon: Icons.calendar_today_outlined,
                        iconBg: const Color(0xFFE4F2FD),
                        iconColor: HomeColors.blue,
                        label: 'Date',
                        value: controller.dateLabel,
                        onTap: _dateSheet,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilterCard(
                        icon: Icons.access_time,
                        iconBg: HomeColors.soft,
                        iconColor: HomeColors.text,
                        label: 'Shift',
                        value: controller.shiftLabel,
                        onTap: _shiftSheet,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),

                // ---- Employees data (donut) ----
                const Padding(
                    padding: EdgeInsets.only(left: 4),
                    child: SmallLabel('Employees data')),
                const SizedBox(height: 10),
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
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          children: [
                            for (var i = 0; i < 3; i++)
                              LegendRow(
                                color: colors[i],
                                label: HomeController.tabTitles[i],
                                count: counts[i],
                                selected: tab == i,
                                onTap: () => controller.tab.value = i,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // ---- List ----
                Row(
                  children: [
                    Expanded(
                      child: Text(HomeController.tabTitles[tab],
                          style: GoogleFonts.inter(
                              fontSize: 22, fontWeight: FontWeight.w800)),
                    ),
                    Text('${shown.length} people',
                        style: GoogleFonts.inter(
                            color: HomeColors.label, fontSize: 15)),
                  ],
                ),
                const SizedBox(height: 12),
                if (shown.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: EmptyState(
                        icon: Icons.people_outline, title: 'No employees here'),
                  )
                else
                  for (final e in shown) ...[
                    PersonTile(
                      name: personName(e),
                      code: empCode(e),
                      subtitle: _subtitle(tab, e),
                      worked: tab == 0 ? controller.workedFor(e) : '',
                      late: tab == 0 && controller.isLate(e),
                      onTap: () => showDetailsSheet(personName(e), e),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _vDivider() => Container(
      width: 1, margin: const EdgeInsets.symmetric(vertical: 4), color: const Color(0xFFE5E9EF));
}
