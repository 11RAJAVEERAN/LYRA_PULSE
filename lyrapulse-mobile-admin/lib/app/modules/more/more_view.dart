import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_avatar.dart';
import '../../core/widgets/info_card.dart';
import '../../routes/app_routes.dart';
import 'more_controller.dart';

class MoreView extends GetView<MoreController> {
  const MoreView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.pagePadding,
          4,
          AppDimensions.pagePadding,
          AppDimensions.pagePadding,
        ),
        children: [
          Obx(() => Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      AppAvatar(name: controller.name, radius: 24),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(controller.name,
                                style: AppTextStyles.title.copyWith(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                )),
                            if (controller.subtitle.isNotEmpty)
                              Text(controller.subtitle,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.muted,
                                  )),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              )),
          const SectionTitle('Organization'),
          _group([
            _Item(Icons.business, 'Branches', () => Get.toNamed(Routes.branches)),
            _Item(Icons.apartment, 'Departments', () => Get.toNamed(Routes.departments)),
            _Item(Icons.badge, 'Designations', () => Get.toNamed(Routes.designations)),
          ]),
          const SectionTitle('Attendance'),
          _group([
            _Item(Icons.access_time_filled, 'Shifts', () => Get.toNamed(Routes.shifts)),
          ]),
          const SectionTitle('Account'),
          _group([
            _Item(Icons.logout, 'Logout', controller.confirmLogout,
                color: AppColors.danger),
          ]),
        ],
      ),
    );
  }

  Widget _group(List<_Item> items) => Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              ListTile(
                visualDensity: VisualDensity.compact,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                leading: Icon(items[i].icon, color: items[i].color ?? AppColors.primary),
                title: Text(items[i].title,
                    style: AppTextStyles.body.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: items[i].color ?? AppColors.textPrimary,
                    )),
                trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
                onTap: items[i].onTap,
              ),
              if (i != items.length - 1) const Divider(indent: 56),
            ],
          ],
        ),
      );
}

class _Item {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Color? color;
  _Item(this.icon, this.title, this.onTap, {this.color});
}
