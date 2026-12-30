import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/formatters.dart';
import '../utils/helpers.dart';
import 'app_avatar.dart';
import 'details_sheet.dart';
import 'status_chip.dart';

class AttendanceTile extends StatelessWidget {
  final Map<String, dynamic> item;
  const AttendanceTile({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final name = personName(item);
    final status = '${pick(item, ['status', 'attendance_status'], '-')}';
    final inT = fmtTime(pick(item, ['check_in', 'check_in_time', 'in_time']));
    final outT =
        fmtTime(pick(item, ['check_out', 'check_out_time', 'out_time']));

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showDetailsSheet(name, item),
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
                          color: AppColors.textPrimary,
                          fontWeight: AppTextStyles.weightSemiBold,
                          fontSize: AppTextStyles.size13,
                        )),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.login,
                            size: 14, color: AppColors.success),
                        const SizedBox(width: 4),
                        Text(inT,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.muted,
                              fontSize: AppTextStyles.size11,
                            )),
                        const SizedBox(width: 8),
                        const Icon(Icons.logout,
                            size: 14, color: AppColors.danger),
                        const SizedBox(width: 4),
                        Text(outT,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.muted,
                              fontSize: AppTextStyles.size11,
                            )),
                      ],
                    ),
                  ],
                ),
              ),
              StatusChip(status),
            ],
          ),
        ),
      ),
    );
  }
}
