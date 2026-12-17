import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_text_styles.dart';
import '../../routes/app_routes.dart';
import 'menu_controller.dart';
import '../employee_management/employee_management_routes.dart';

class MoreView extends GetView<MoreController> {
  const MoreView({super.key});

  static final _border = AppColors.muted.withOpacity(0.18);
  static final _soft = AppColors.primary.withOpacity(0.10);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.pagePadding,
            12,
            AppDimensions.pagePadding,
            AppDimensions.pagePadding,
          ),
          children: [
            _header(),
            const SizedBox(height: 20),
            _profileCard(),
            const SizedBox(height: 12),
            _orgCard(),
            const SizedBox(height: 12),
            // _referCard(),
            // const SizedBox(height: 24),
            _sectionLabel('ORGANIZATION'),
            const SizedBox(height: 10),
            _group([
              _Item(
                Icons.people_alt_rounded,
                'Employee List',
                'View and manage employees',
                () => Get.toNamed(EmployeeManagementRoutes.employees),
              ),
              _Item(Icons.business_rounded, 'Branches', 'Manage your branches',
                  () => Get.toNamed(Routes.branches)),
              _Item(
                  Icons.apartment_rounded,
                  'Departments',
                  'Teams and departments',
                  () => Get.toNamed(Routes.departments)),
              _Item(
                  Icons.badge_rounded,
                  'Designations',
                  'Roles and designations',
                  () => Get.toNamed(Routes.designations)),
            ]),
            const SizedBox(height: 24),
            _sectionLabel('ATTENDANCE'),
            const SizedBox(height: 10),
            _group([
              _Item(Icons.access_time_filled_rounded, 'Shifts',
                  'Plan employee shifts', () => Get.toNamed(Routes.shifts)),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Expanded(
          child: Text('Menu',
              style: AppTextStyles.headline.copyWith(
                fontSize: AppTextStyles.size25,
                color: AppColors.textPrimary,
              )),
        ),
        OutlinedButton.icon(
          onPressed: controller.confirmLogout,
          icon: const Icon(Icons.logout_rounded, size: 20),
          label: Text(
            'Logout',
            style: AppTextStyles.label.copyWith(fontSize: AppTextStyles.size12),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.danger,
            backgroundColor: AppColors.danger.withOpacity(0.06),
            side: BorderSide(color: AppColors.danger.withOpacity(0.35)),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
      ],
    );
  }

  BoxDecoration get _cardDeco => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      );

  Widget _profileCard() {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {}, // view profile route inga podunga
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDeco,
        child: Row(
          children: [
            Container(
              width: 55,
              height: 55,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Obx(() => Text(
                    controller.initials,
                    style: AppTextStyles.title
                        .copyWith(fontSize: AppTextStyles.size14, color: AppColors.surface),
                  )),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Obx(() => Text(controller.name.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title.copyWith(fontSize: AppTextStyles.size14))),
                  const SizedBox(height: 4),
                  Obx(() => Row(
                        children: [
                          if (controller.idText.isNotEmpty) ...[
                            Text('ID: ${controller.idText}',
                                style: AppTextStyles.bodySmall
                                    .copyWith(fontSize: AppTextStyles.size11)),
                            Text('  ·  ',
                                style: AppTextStyles.bodySmall
                                    .copyWith(fontSize: AppTextStyles.size11)),
                          ],
                          Text('View profile',
                              style: AppTextStyles.label.copyWith(
                                fontSize: AppTextStyles.size12,
                                color: AppColors.primary,
                              )),
                        ],
                      )),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }

  Widget _iconBox(IconData icon, {double size = 48}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: _soft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: AppColors.primary, size: 22),
    );
  }

  Widget _orgCard() {
    return Obx(() => InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: controller.toggleOrg,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: _cardDeco,
            child: Row(
              children: [
                _iconBox(Icons.apps_rounded),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ORGANIZATION',
                          style: AppTextStyles.label.copyWith(
                            fontSize: AppTextStyles.size12,
                            letterSpacing: 1.2,
                            color: AppColors.textSecondary,
                          )),
                      const SizedBox(height: 2),
                      Text(
                          controller.orgName.isEmpty ? '-' : controller.orgName,
                          style: AppTextStyles.title.copyWith(fontSize: AppTextStyles.size14)),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: controller.orgExpanded.value ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.keyboard_arrow_down_rounded,
                      color: AppColors.muted),
                ),
              ],
            ),
          ),
        ));
  }


  // Widget _referCard() {
  //   return InkWell(
  //     borderRadius: BorderRadius.circular(20),
  //     onTap: () {}, // refer & earn route inga podunga
  //     child: Container(
  //       padding: const EdgeInsets.all(14),
  //       decoration: BoxDecoration(
  //         borderRadius: BorderRadius.circular(20),
  //         gradient: LinearGradient(
  //           colors: [AppColors.primary, AppColors.primary.withOpacity(0.85)],
  //           begin: Alignment.centerLeft,
  //           end: Alignment.centerRight,
  //         ),
  //         boxShadow: [
  //           BoxShadow(
  //               color: AppColors.primary.withOpacity(0.25),
  //               blurRadius: 16,
  //               offset: const Offset(0, 6)),
  //         ],
  //       ),
  //       child: Row(
  //         children: [
  //           Container(
  //             width: 52,
  //             height: 52,
  //             decoration: BoxDecoration(
  //               color: AppColors.surface.withOpacity(0.2),
  //               borderRadius: BorderRadius.circular(14),
  //             ),
  //             child:
  //                 const Icon(Icons.card_giftcard_rounded, color: AppColors.surface),
  //           ),
  //           const SizedBox(width: 14),
  //           Expanded(
  //             child: Column(
  //               crossAxisAlignment: CrossAxisAlignment.start,
  //               children: [
  //                 Text('Refer & Earn',
  //                     style: AppTextStyles.title
  //                         .copyWith(fontSize: AppTextStyles.size14, color: AppColors.surface)),
  //                 const SizedBox(height: 2),
  //                 Text('Invite businesses & earn cashback',
  //                     style: AppTextStyles.bodySmall.copyWith(
  //                       fontSize: AppTextStyles.size11,
  //                       color: AppColors.surface.withOpacity(0.9),
  //                     )),
  //               ],
  //             ),
  //           ),
  //           const Icon(Icons.chevron_right_rounded, color: AppColors.surface),
  //         ],
  //       ),
  //     ),
  //   );
  // }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Text(text,
            style: AppTextStyles.label.copyWith(
              fontSize: AppTextStyles.size12,
              letterSpacing: 1.4,
              color: AppColors.textSecondary,
            )),
      );

  Widget _group(List<_Item> items) {
    return Container(
      decoration: _cardDeco,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            InkWell(
              onTap: items[i].onTap,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Row(
                  children: [
                    _iconBox(items[i].icon, size: 46),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(items[i].title,
                              style:
                                  AppTextStyles.title.copyWith(fontSize: AppTextStyles.size14)),
                          const SizedBox(height: 2),
                          Text(items[i].subtitle,
                              style: AppTextStyles.bodySmall
                                  .copyWith(fontSize: AppTextStyles.size11)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded,
                        color: AppColors.muted),
                  ],
                ),
              ),
            ),
            if (i != items.length - 1)
              Divider(height: 1, indent: 78, color: _border),
          ],
        ],
      ),
    );
  }
}

class _Item {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  _Item(this.icon, this.title, this.subtitle, this.onTap);
}
