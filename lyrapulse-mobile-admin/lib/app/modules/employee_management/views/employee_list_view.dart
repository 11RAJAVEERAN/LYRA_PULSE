import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../controllers/employee_list_controller.dart';
import '../employee_management_routes.dart';
import '../models/employee_model.dart';

class EmployeeListView extends GetView<EmployeeListController> {
  const EmployeeListView({super.key});

  static const bg = AppColors.employeeBackground;
  static const blue = AppColors.employeePrimary;
  static const ink = AppColors.employeeInk;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 16, 14),
              child: Row(
                children: [
                  IconButton(
                    onPressed: Get.back,
                    icon: const Icon(Icons.arrow_back, size: 25),
                    color: ink,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'All Employees',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.screenTitle.copyWith(color: ink),
                    ),
                  ),

                  // Add Employee
                  ElevatedButton.icon(
                    onPressed: () async {
                      final created = await Get.toNamed(
                        EmployeeManagementRoutes.addEmployee,
                      );
                      if (created == true) {
                        await controller.loadEmployees();
                      }
                    },
                    icon: const Icon(Icons.add, size: 19),
                    label: Text(
                      'Add',
                      style: AppTextStyles.button,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: AppColors.surface,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  // Biometrics
                  OutlinedButton(
                    onPressed: () {
                      Get.snackbar(
                        'Biometrics',
                        'Open employee biometric enrollment from the employee profile.',
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: blue,
                      side: const BorderSide(color: blue),
                      padding: const EdgeInsets.all(12),
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Icon(Icons.fingerprint, size: 23),
                  ),
                ],
              ),
            ),

            // Employee List
            Expanded(
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                if (controller.errorMessage.value.isNotEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            controller.errorMessage.value,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.body.copyWith(
                              height: 1.4,
                              color: AppColors.error,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: controller.loadEmployees,
                            child: Text(
                              'Retry',
                              style: AppTextStyles.button,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: controller.loadEmployees,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    children: [
                      // Organization
                      Text(
                        'ORGANIZATION',
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.textSecondary,
                          letterSpacing: 1.2,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        'Hotel Devi',
                        style: AppTextStyles.employeeSectionHeading.copyWith(
                          color: ink,
                        ),
                      ),

                      const SizedBox(height: 22),

                      // Search
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              onChanged: (value) {
                                controller.searchText.value = value;
                              },
                              style: AppTextStyles.body.copyWith(color: ink),
                              decoration: InputDecoration(
                                hintText: 'Search name or ID',
                                hintStyle: AppTextStyles.body.copyWith(
                                  color: AppColors.muted,
                                ),
                                prefixIcon: const Icon(
                                  Icons.search,
                                  color: AppColors.muted,
                                ),
                                filled: true,
                                fillColor: AppColors.surface,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 18,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              color: AppColors.employeeFilterBackground,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.tune,
                              color: blue,
                              size: 26,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 22),

                      // Sort
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            Text(
                              'SORT',
                              style: AppTextStyles.label.copyWith(
                                color: AppColors.textSecondary,
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const _SortChip('Employee', selected: true),
                            const SizedBox(width: 8),
                            const _SortChip('Biometrics'),
                            const SizedBox(width: 8),
                            const _SortChip('NFC'),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Employee Count
                      Obx(
                        () => Text(
                          '${controller.filteredEmployees.length} EMPLOYEES   ◉ Biometric   ))) NFC',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            letterSpacing: .5,
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Employee Cards
                      Obx(() {
                        final list = controller.filteredEmployees;

                        if (list.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 55),
                            child: Center(
                              child: Text(
                                'No employees found',
                                style: AppTextStyles.body.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          );
                        }

                        return Column(
                          children: list.map((employee) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 15),
                              child: _EmployeeCard(
                                employee: employee,
                                onTap: () {
                                  controller.openInsights(employee);
                                },
                              ),
                            );
                          }).toList(),
                        );
                      }),
                    ],
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

// Sort Chip
class _SortChip extends StatelessWidget {
  const _SortChip(
    this.label, {
    this.selected = false,
  });

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: selected ? AppColors.primaryBlue : AppColors.surface,
        border: Border.all(
          color:
              selected ? AppColors.primaryBlue : AppColors.employeeSortBorder,
          width: selected ? 1.6 : 1,
        ),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTextStyles.label.copyWith(
              color: selected
                  ? AppColors.surface
                  : AppColors.employeeFilterInactiveText,
            ),
          ),
          const SizedBox(width: 5),
          const Icon(
            Icons.unfold_more,
            size: 15,
          ),
        ],
      ),
    );
  }
}

// Employee Card
class _EmployeeCard extends StatelessWidget {
  const _EmployeeCard({
    required this.employee,
    required this.onTap,
  });

  final EmployeeModel employee;
  final VoidCallback onTap;

  static const colors = [
    AppColors.employeeAvatarClay,
    AppColors.employeeAvatarMauve,
    AppColors.employeeAvatarSage,
    AppColors.employeeAvatarCoral,
    AppColors.employeeAvatarTeal,
    AppColors.employeeAvatarLavender,
  ];

  @override
  Widget build(BuildContext context) {
    final color = colors[employee.id.abs() % colors.length];

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.employeeCardBorder,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: color,
                child: Text(
                  employee.initials,
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.surface,
                    fontWeight: AppTextStyles.weightBold,
                    fontSize: AppTextStyles.size17,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      employee.name.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title.copyWith(
                        color: AppColors.employeeInk,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        children: [
                          if (employee.employeeCode.isNotEmpty)
                            TextSpan(
                              text: '${employee.employeeCode}  •  ',
                              style: AppTextStyles.label.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          TextSpan(
                            text: employee.designation,
                            style: AppTextStyles.body.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.employeeStatusBackground,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '● ${employee.status}',
                        style: AppTextStyles.status.copyWith(
                          color: AppColors.employeeInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: employee.biometricEnrolled
                      ? AppColors.employeeBiometricBackground
                      : AppColors.employeeBiometricUnavailableBackground,
                  border: Border.all(
                    color: employee.biometricEnrolled
                        ? AppColors.employeeBiometricBorder
                        : AppColors.employeeBiometricUnavailableBorder,
                  ),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  Icons.fingerprint,
                  color: employee.biometricEnrolled
                      ? AppColors.employeeBiometricSuccess
                      : AppColors.employeeBiometricMuted,
                  size: 30,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
