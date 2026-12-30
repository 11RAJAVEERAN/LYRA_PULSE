import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/theme/app_colors.dart';

import '../approvals_controller.dart';
import '../models/approval_item_model.dart';
import '../../../core/theme/app_text_styles.dart';

class ApprovalFilterChips extends GetView<ApprovalsController> {
  const ApprovalFilterChips({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Obx(() {
        final selected = controller.selectedType.value;
        // items.length read pannuna Obx refresh aagum
        controller.items.length;
        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: ApprovalType.values.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (_, i) {
            final type = ApprovalType.values[i];
            final isSel = type == selected;
            final count = controller.countFor(type);
            return GestureDetector(
              onTap: () => controller.selectType(type),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: isSel
                      ? AppColors.primary.withValues(alpha: 0.10)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isSel ? AppColors.primary : AppColors.border,
                    width: isSel ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      type.label,
                      style: AppTextStyles.bodySmall.copyWith(
                        color:
                            isSel ? AppColors.primary : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: isSel ? AppColors.surface : AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$count',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: isSel
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      }),
    );
  }
}
