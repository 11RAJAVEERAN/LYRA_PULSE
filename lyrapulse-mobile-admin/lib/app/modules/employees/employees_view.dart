import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/helpers.dart';
import '../../core/widgets/app_avatar.dart';
import '../../core/widgets/list_state_view.dart';
import '../../core/widgets/status_chip.dart';
import '../../routes/app_routes.dart';
import 'employees_controller.dart';

class EmployeesView extends GetView<EmployeesController> {
  const EmployeesView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Employees')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.pagePadding,
              4,
              AppDimensions.pagePadding,
              6,
            ),
            child: TextField(
              onChanged: (v) => controller.query.value = v,
              decoration: const InputDecoration(
                hintText: 'Search by name, code or phone',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Obx(() => Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.pagePadding,
                  0,
                  AppDimensions.pagePadding,
                  4,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('${controller.visible.length} employees',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.muted,
                      )),
                ),
              )),
          Expanded(
            child: ListStateView(
              controller: controller,
              emptyTitle: 'No employees found',
              emptyIcon: Icons.people_outline,
              itemBuilder: (e) => _EmployeeTile(item: e),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmployeeTile extends StatelessWidget {
  final Map<String, dynamic> item;
  const _EmployeeTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final name = personName(item);
    final parts = <String>[
      textOf(
          pick(item, ['employee_code', 'emp_code', 'code', 'employee_id'], '')),
      textOf(pick(item, ['designation_name', 'designation'], '')),
      textOf(pick(item, ['department_name', 'department'], '')),
    ].where((s) => s.isNotEmpty).toList();

    String? status;
    if (item['status'] != null) {
      status = '${item['status']}';
    } else if (item['is_active'] is bool) {
      status = item['is_active'] ? 'Active' : 'Inactive';
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Get.toNamed(Routes.employeeDetail, arguments: item['id']),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              AppAvatar(name: name),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.label.copyWith(
                          fontWeight: AppTextStyles.weightSemiBold,
                          fontSize: AppTextStyles.size14,
                        )),
                    if (parts.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(parts.join('  •  '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.muted,
                          )),
                    ],
                  ],
                ),
              ),
              if (status != null) StatusChip(status),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
