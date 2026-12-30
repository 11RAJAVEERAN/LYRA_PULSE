import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

class EmployeeProfileField extends StatelessWidget {
  const EmployeeProfileField({
    super.key,
    required this.label,
    required this.value,
    this.editor,
  });

  final String label;
  final String? value;
  final Widget? editor;

  @override
  Widget build(BuildContext context) {
    final displayValue =
        value == null || value!.trim().isEmpty ? '—' : value!.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
              fontWeight: AppTextStyles.weightMedium,
            ),
          ),
          const SizedBox(height: 6),
          if (editor != null)
            editor!
          else
            Text(
              displayValue,
              style: AppTextStyles.body.copyWith(
                fontWeight: AppTextStyles.weightSemiBold,
              ),
            ),
        ],
      ),
    );
  }
}
