import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';
import '../utils/formatters.dart';
import 'info_card.dart';

/// Edha tap pannalum full details bottom-sheet-la kaattum.
void showDetailsSheet(String title, Map<String, dynamic> data) {
  final rows = detailRows(data);
  Get.bottomSheet(
    Container(
      constraints: BoxConstraints(maxHeight: Get.height * 0.7),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimensions.cardRadius),
        ),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 3,
              decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.pagePadding,
                12,
                AppDimensions.pagePadding,
                4,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(title,
                    style: AppTextStyles.title.copyWith(
                      fontSize: AppTextStyles.size16,
                      fontWeight: AppTextStyles.weightSemiBold,
                    )),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.pagePadding,
                  0,
                  AppDimensions.pagePadding,
                  AppDimensions.pagePadding,
                ),
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    InfoRow(rows[i].key, rows[i].value),
                    if (i != rows.length - 1) const Divider(),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    isScrollControlled: true,
  );
}
