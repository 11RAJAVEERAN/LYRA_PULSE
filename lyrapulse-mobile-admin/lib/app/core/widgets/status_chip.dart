import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';
import '../utils/formatters.dart';

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});

  static Color colorFor(String s) {
    final v = s.toLowerCase();
    if (v.contains('absent') ||
        v.contains('inactive') ||
        v.contains('reject') ||
        v.contains('fail')) {
      return AppColors.danger;
    }
    if (v.contains('late') ||
        v.contains('pending') ||
        v.contains('half') ||
        v.contains('leave')) {
      return AppColors.warning;
    }
    if (v.contains('present') ||
        v.contains('active') ||
        v.contains('approv') ||
        v.contains('success')) {
      return AppColors.success;
    }
    return AppColors.muted;
  }

  @override
  Widget build(BuildContext context) {
    final c = colorFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppDimensions.inputRadius),
      ),
      child: Text(
        labelOf(status),
        style: AppTextStyles.bodySmall.copyWith(
          color: c,
          fontSize: AppTextStyles.size11,
          fontWeight: AppTextStyles.weightMedium,
        ),
      ),
    );
  }
}
