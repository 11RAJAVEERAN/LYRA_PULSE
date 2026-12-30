import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/employee_menu_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

class EmployeeMenuView extends GetView<EmployeeMenuController> {
  const EmployeeMenuView({super.key});

  static const bg = AppColors.employeeBackground;
  static const blue = AppColors.employeeMenuBlue;
  static const ink = AppColors.employeeInk;
  static const muted = AppColors.employeeMutedText;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          children: [
            Row(
              children: [
                Text(
                  'Menu',
                  style: AppTextStyles.screenTitle.copyWith(color: ink),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: () => controller.showNotConnected('Logout'),
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Logout'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.employeeMenuLogout,
                    side: const BorderSide(
                        color: AppColors.employeeMenuLogoutBorder),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 26),
            _surface(
              child: Row(
                children: [
                  _avatar('AD', blue),
                  const SizedBox(width: 16),
                  Expanded(
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ADMIN',
                        style: AppTextStyles.title.copyWith(color: ink),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Lyra Pulse Admin  ·  View profile',
                        style: AppTextStyles.bodySmall.copyWith(color: muted),
                      ),
                    ],
                  )),
                  const Icon(Icons.chevron_right, color: muted, size: 28),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _surface(
              child: Row(
                children: [
                  _iconBox(Icons.grid_view_rounded),
                  const SizedBox(width: 16),
                  Expanded(
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ORGANIZATION',
                        style: AppTextStyles.status.copyWith(
                          color: muted,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Organization',
                        style: AppTextStyles.title.copyWith(color: ink),
                      ),
                    ],
                  )),
                  const Icon(Icons.keyboard_arrow_down, color: muted),
                ],
              ),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () => controller.showNotConnected('Refer & Earn'),
              borderRadius: BorderRadius.circular(22),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    AppColors.employeeMenuGradientStart,
                    AppColors.employeeMenuGradientEnd
                  ]),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.card_giftcard,
                      color: AppColors.surface,
                      size: 34,
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Refer & Earn',
                            style: AppTextStyles.sectionHeading.copyWith(
                              color: AppColors.surface,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Invite businesses & earn cashback',
                            style: AppTextStyles.body.copyWith(
                              color: AppColors.employeeMenuGradientText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      color: AppColors.surface,
                      size: 28,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 34),
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 14),
              child: Text(
                'MANAGE',
                style: AppTextStyles.label.copyWith(
                  color: muted,
                  letterSpacing: 1.5,
                ),
              ),
            ),
            _surface(
              padding: EdgeInsets.zero,
              child: Column(children: [
                _menuItem(Icons.people_alt_rounded, 'Employee List',
                    'View and edit employees',
                    onTap: controller.openEmployees),
                _menuItem(Icons.account_tree_rounded, 'Organization Chart',
                    'Who reports to whom',
                    onTap: () =>
                        controller.showNotConnected('Organization Chart')),
                _menuItem(
                    Icons.swap_horiz_rounded, 'Roster', 'Plan employee shifts',
                    onTap: () => controller.showNotConnected('Roster')),
                _menuItem(
                    Icons.verified_user_rounded,
                    'Background Verification',
                    'Verify any employee, any branch',
                    onTap: () =>
                        controller.showNotConnected('Background Verification')),
                _menuItem(Icons.track_changes_rounded, 'Geo Tracking',
                    'Seats and tracked staff by branch',
                    onTap: () => controller.showNotConnected('Geo Tracking')),
                _menuItem(
                    Icons.campaign_rounded, 'Announcements', 'Company updates',
                    onTap: () => controller.showNotConnected('Announcements'),
                    last: true),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _surface(
      {required Widget child, EdgeInsets padding = const EdgeInsets.all(18)}) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.employeeMenuBorder),
      ),
      child: child,
    );
  }

  Widget _avatar(String text, Color color) => Container(
        width: 72,
        height: 72,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(17)),
        child: Text(
          text,
          style: AppTextStyles.headline.copyWith(color: AppColors.surface),
        ),
      );

  Widget _iconBox(IconData icon) => Container(
        width: 66,
        height: 66,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: AppColors.employeeMenuIconBackground,
            borderRadius: BorderRadius.circular(16)),
        child: Icon(icon, color: blue, size: 29),
      );

  Widget _menuItem(IconData icon, String title, String subtitle,
      {required VoidCallback onTap, bool last = false}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(
                  bottom: BorderSide(color: AppColors.employeeMenuDivider)),
        ),
        child: Row(children: [
          _iconBox(icon),
          const SizedBox(width: 17),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(
                  title,
                  style: AppTextStyles.title.copyWith(color: ink),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: AppTextStyles.bodySmall.copyWith(color: muted),
                ),
              ])),
          const Icon(Icons.chevron_right, color: muted, size: 26),
        ]),
      ),
    );
  }
}
