import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/attendance_tile.dart';
import '../../core/widgets/list_state_view.dart';
import 'attendance_controller.dart';

class AttendanceView extends GetView<AttendanceController> {
  const AttendanceView({super.key});

  Future<void> _pickDate(BuildContext context) async {
    final d = await showDatePicker(
      context: context,
      initialDate: controller.date.value,
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
    );
    if (d != null) controller.setDate(d);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Attendance')),
      body: Column(
        children: [
          // Date bar
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.pagePadding,
              4,
              AppDimensions.pagePadding,
              6,
            ),
            child: Card(
              child: Obx(() => Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () => controller.shiftDay(-1),
                      ),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(
                            AppDimensions.inputRadius,
                          ),
                          onTap: () => _pickDate(context),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.calendar_month,
                                    size: 18, color: AppColors.primary),
                                const SizedBox(width: 8),
                                Text(
                                  controller.isToday
                                      ? 'Today, ${DateFormat('dd MMM').format(controller.date.value)}'
                                      : DateFormat('EEE, dd MMM yyyy')
                                          .format(controller.date.value),
                                  style: AppTextStyles.bodySmall.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed:
                            controller.isToday ? null : () => controller.shiftDay(1),
                      ),
                    ],
                  )),
            ),
          ),
          // Status filter chips
          SizedBox(
            height: 36,
            child: Obx(() => ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.pagePadding,
                  ),
                  children: [
                    for (final f in AttendanceController.filters)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(f),
                          selected: controller.statusFilter.value == f,
                          onSelected: (_) => controller.statusFilter.value = f,
                          selectedColor: AppColors.primarySoft,
                          labelStyle: AppTextStyles.bodySmall.copyWith(
                            fontSize: 12,
                            color: controller.statusFilter.value == f
                                ? AppColors.primary
                                : AppColors.muted,
                            fontWeight: FontWeight.w500,
                          ),
                          side: const BorderSide(color: AppColors.border),
                          showCheckmark: false,
                        ),
                      ),
                  ],
                )),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: ListStateView(
              controller: controller,
              emptyTitle: 'No attendance records',
              emptyIcon: Icons.event_busy,
              itemBuilder: (e) => AttendanceTile(item: e),
            ),
          ),
        ],
      ),
    );
  }
}
