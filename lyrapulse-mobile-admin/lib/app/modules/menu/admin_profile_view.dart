import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'menu_controller.dart';

class AdminProfileView extends StatelessWidget {
  const AdminProfileView({super.key, required this.controller});

  final MoreController controller;

  String getValue(List<String> keys) {
    for (final key in keys) {
      final value = controller.admin[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return 'Not available';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
      ),
      body: Obx(() {
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.surfaceBorder),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 42,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      controller.initials,
                      style: AppTextStyles.headline.copyWith(
                        color: Colors.white,
                        fontSize: 26,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    controller.name,
                    style: AppTextStyles.title.copyWith(fontSize: 20),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    controller.subtitle.isEmpty
                        ? 'Administrator'
                        : controller.subtitle,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            Text(
              'PERSONAL INFORMATION',
              style: AppTextStyles.label.copyWith(
                color: AppColors.textSecondary,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 12),
            _infoCard([
              _ProfileField(Icons.badge_outlined, 'Employee ID',
                  getValue(['employee_id', 'emp_id', 'id'])),
              _ProfileField(Icons.person_outline, 'Full Name', controller.name),
              _ProfileField(Icons.email_outlined, 'Email', getValue(['email'])),
              _ProfileField(Icons.phone_outlined, 'Phone',
                  getValue(['phone', 'mobile', 'phone_number'])),
              _ProfileField(Icons.work_outline, 'Role',
                  getValue(['role', 'user_type'])),
              _ProfileField(Icons.apartment_outlined, 'Department',
                  getValue(['department_name', 'department'])),
              _ProfileField(Icons.assignment_ind_outlined, 'Designation',
                  getValue(['designation_name', 'designation'])),
              _ProfileField(Icons.business_outlined, 'Branch',
                  getValue(['branch_name', 'branch'])),
              _ProfileField(
                Icons.domain_outlined,
                'Organization',
                controller.orgName.isEmpty
                    ? 'Not available'
                    : controller.orgName,
              ),
              _ProfileField(Icons.location_on_outlined, 'Address',
                  getValue(['address', 'full_address'])),
            ]),
          ],
        );
      }),
    );
  }

  Widget _infoCard(List<_ProfileField> fields) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        children: [
          for (int i = 0; i < fields.length; i++) ...[
            ListTile(
              leading: Icon(fields[i].icon, color: AppColors.primary),
              title: Text(
                fields[i].title,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              subtitle: Text(
                fields[i].value,
                style: AppTextStyles.title.copyWith(fontSize: 14),
              ),
            ),
            if (i != fields.length - 1)
              Divider(height: 1, color: AppColors.surfaceBorder),
          ],
        ],
      ),
    );
  }
}

class _ProfileField {
  final IconData icon;
  final String title;
  final String value;

  const _ProfileField(this.icon, this.title, this.value);
}
