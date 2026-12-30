import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/helpers.dart';
import '../../core/widgets/app_avatar.dart';
import '../../core/widgets/attendance_tile.dart';
import '../../core/widgets/info_card.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/status_chip.dart';
import 'employee_detail_controller.dart';

class EmployeeDetailView extends GetView<EmployeeDetailController> {
  const EmployeeDetailView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Employee')),
      body: Obx(() {
        if (controller.loading.value) return const LoadingView();
        if (controller.data.isEmpty) {
          return ErrorState(
              message: controller.error.value ?? 'Unable to load employee',
              onRetry: controller.load);
        }
        final e = controller.data;
        final name = personName(e);
        final sub = [
          textOf(pick(e, ['designation_name', 'designation'], '')),
          textOf(pick(e, ['department_name', 'department'], '')),
        ].where((s) => s.isNotEmpty).join('  •  ');
        String? status;
        if (e['status'] != null) {
          status = '${e['status']}';
        } else if (e['is_active'] is bool) {
          status = e['is_active'] ? 'Active' : 'Inactive';
        }

        return RefreshIndicator(
          onRefresh: controller.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.pagePadding,
              4,
              AppDimensions.pagePadding,
              AppDimensions.pagePadding,
            ),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppDimensions.pagePadding),
                  child: Column(
                    children: [
                      AppAvatar(name: name, radius: 28),
                      const SizedBox(height: 8),
                      Text(name,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.title.copyWith(
                            fontSize: AppTextStyles.size16,
                            fontWeight: AppTextStyles.weightSemiBold,
                          )),
                      if (sub.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(sub,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.muted,
                            )),
                      ],
                      if (status != null) ...[
                        const SizedBox(height: 10),
                        StatusChip(status),
                      ],
                    ],
                  ),
                ),
              ),
              const SectionTitle('Details'),
              InfoCard(rows: detailRows(e)),
              const SectionTitle('Recent attendance'),
              if (controller.history.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: EmptyState(
                      icon: Icons.event_busy, title: 'No attendance records'),
                )
              else
                for (final a in controller.history.take(10)) ...[
                  AttendanceTile(item: a),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        );
      }),
    );
  }
}
