import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

class EmployeeProfileHeader extends StatelessWidget {
  const EmployeeProfileHeader({
    super.key,
    required this.name,
    required this.designation,
    required this.employeeId,
    this.status,
  });

  final String? name;
  final String? designation;
  final String employeeId;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final displayName = name?.trim() ?? '';
    final displayDesignation = designation?.trim() ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.secondarySoft,
            child: displayName.isEmpty
                ? const Icon(Icons.person_outline, color: AppColors.secondary)
                : Text(
                    displayName[0].toUpperCase(),
                    style: AppTextStyles.headline.copyWith(
                      color: AppColors.secondary,
                    ),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName.isEmpty ? '—' : displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.title,
                ),
                const SizedBox(height: 5),
                Text(
                  [
                    if (displayDesignation.isNotEmpty) displayDesignation,
                    'Employee ID: $employeeId',
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall,
                ),
              ],
            ),
          ),
          if (status != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: status == 'Active'
                    ? AppColors.successBackground
                    : AppColors.errorBackground,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                status ?? '',
                style: AppTextStyles.status.copyWith(
                  color: status == 'Active'
                      ? AppColors.successDark
                      : AppColors.errorDark,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
