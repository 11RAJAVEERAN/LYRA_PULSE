import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/helpers.dart';
import 'details_sheet.dart';
import 'status_chip.dart';

/// Branches / Shifts / Departments / Designations - ellathukum oru style tile.
class MasterTile extends StatelessWidget {
  final Map<String, dynamic> item;
  final IconData icon;
  final String subtitle;
  const MasterTile(
      {super.key, required this.item, required this.icon, this.subtitle = ''});

  @override
  Widget build(BuildContext context) {
    final title =
        textOf(pick(item, ['name', 'title', 'code'], 'ID ${item['id']}'));
    String? status;
    if (item['status'] != null) {
      status = '${item['status']}';
    } else if (item['is_active'] is bool) {
      status = item['is_active'] ? 'Active' : 'Inactive';
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showDetailsSheet(title, item),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: AppColors.primary),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: AppTextStyles.weightSemiBold,
                          fontSize: AppTextStyles.size14,
                        )),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.muted,
                            fontSize: AppTextStyles.size12,
                          )),
                    ],
                  ],
                ),
              ),
              if (status != null) StatusChip(status),
            ],
          ),
        ),
      ),
    );
  }
}
