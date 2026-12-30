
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

  static const Color _navy = Color(0xFF172554);
  static const Color _purple = Color(0xFF6D5CE7);
  static const Color _background = Color(0xFFF5F7FC);
  static const Color _border = Color(0xFFE8ECF4);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.pagePadding,
            16,
            AppDimensions.pagePadding,
            28,
          ),
          children: [
            _header(context),
            const SizedBox(height: 22),
            _profileCard(),
            const SizedBox(height: 14),
            _orgCard(),
            const SizedBox(height: 26),

            _sectionLabel(
              'ORGANIZATION',
              Icons.business_center_rounded,
            ),
            const SizedBox(height: 12),

            _group([
              _Item(
                Icons.people_alt_rounded,
                'Employee List',
                'View and manage employees',
                const Color(0xFF4F46E5),
                () => Get.toNamed(EmployeeManagementRoutes.employees),
              ),
              _Item(
                Icons.business_rounded,
                'Branches',
                'Manage your branches',
                const Color(0xFF0891B2),
                () => Get.toNamed(Routes.branches),
              ),
              _Item(
                Icons.apartment_rounded,
                'Departments',
                'Teams and departments',
                const Color(0xFF8B5CF6),
                () => Get.toNamed(Routes.departments),
              ),
              _Item(
                Icons.badge_rounded,
                'Designations',
                'Roles and designations',
                const Color(0xFFDB8B27),
                () => Get.toNamed(Routes.designations),
              ),
            ]),

            const SizedBox(height: 26),

            _sectionLabel(
              'ATTENDANCE',
              Icons.access_time_rounded,
            ),
            const SizedBox(height: 12),

            _group([
              _Item(
                Icons.access_time_filled_rounded,
                'Shifts',
                'Plan employee shifts',
                const Color(0xFF0D9488),
                () => Get.toNamed(Routes.shifts),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  // Header

  Widget _header(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Text(
              //   'Settings & More',
              //   style: AppTextStyles.bodySmall.copyWith(
              //     color: AppColors.textSecondary,
              //     fontSize: 12,
              //   ),
              // ),
              // const SizedBox(height: 3),
              Text(
                'Menu',
                style: AppTextStyles.headline.copyWith(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                ),
              ),
            ],
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _showLogoutConfirmation(context),
          icon: const Icon(Icons.logout_rounded, size: 17),
          label: Text(
            'Logout',
            style: AppTextStyles.label.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFDC3545),
            backgroundColor: Colors.white,
            side: const BorderSide(
              color: Color(0xFFF1D5D9),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 11,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
        ),
      ],
    );
  }

  // Profile Card

  Widget _profileCard() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF263B82),
            Color(0xFF6254D9),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _purple.withValues(alpha: 0.20),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 57,
            height: 57,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.30),
              ),
            ),
            child: Obx(
              () => Text(
                controller.initials,
                style: AppTextStyles.title.copyWith(
                  fontSize: 19,
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ADMINISTRATOR',
                  style: AppTextStyles.label.copyWith(
                    color: Colors.white70,
                    fontSize: 10,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 5),
                Obx(
                  () => Text(
                    controller.name.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.title.copyWith(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Obx(
                  () => Text(
                    controller.idText.isEmpty
                        ? 'Admin Account'
                        : 'ID: ${controller.idText}',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: Colors.white70,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.verified_user_rounded,
            color: Colors.white70,
            size: 23,
          ),
        ],
      ),
    );
  }

  // Organization Card

  Widget _orgCard() {
    return Obx(
      () => InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: controller.toggleOrg,
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: _cardDecoration(),
          child: Row(
            children: [
              _iconBox(
                Icons.apartment_rounded,
                const Color(0xFF2563EB),
                size: 49,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR ORGANIZATION',
                      style: AppTextStyles.label.copyWith(
                        fontSize: 10,
                        letterSpacing: 1.1,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      controller.orgName.isEmpty
                          ? '-'
                          : controller.orgName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title.copyWith(
                        fontSize: 14,
                        color: _navy,
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedRotation(
                turns: controller.orgExpanded.value ? 0.5 : 0,
                duration: const Duration(milliseconds: 250),
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Section Title

  Widget _sectionLabel(String title, IconData icon) {
    return Row(
      children: [
        Icon(
          icon,
          color: _purple,
          size: 17,
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: AppTextStyles.label.copyWith(
            color: _navy,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
      ],
    );
  }

  // Menu Group

  Widget _group(List<_Item> items) {
    return Container(
      decoration: _cardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: items[i].onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 15,
                  ),
                  child: Row(
                    children: [
                      _iconBox(
                        items[i].icon,
                        items[i].color,
                        size: 47,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              items[i].title,
                              style: AppTextStyles.title.copyWith(
                                fontSize: 14,
                                color: _navy,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              items[i].subtitle,
                              style: AppTextStyles.bodySmall.copyWith(
                                fontSize: 11,
                                color: const Color(0xFF8993A6),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 29,
                        height: 29,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F5FA),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 13,
                          color: Color(0xFF8792A5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (i != items.length - 1)
              const Divider(
                height: 1,
                thickness: 1,
                indent: 76,
                color: _border,
              ),
          ],
        ],
      ),
    );
  }

  // Icon Box

  Widget _iconBox(
    IconData icon,
    Color color, {
    double size = 48,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Icon(
        icon,
        color: color,
        size: 23,
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: _border,
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF172554).withValues(alpha: 0.035),
          blurRadius: 14,
          offset: const Offset(0, 5),
        ),
      ],
    );
  }

  // Logout Confirmation

  Future<void> _showLogoutConfirmation(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: AppColors.black54,
      builder: (_) => _LogoutConfirmationSheet(
        controller: controller,
      ),
    );
  }
}

// Menu Item Model

class _Item {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  _Item(
    this.icon,
    this.title,
    this.subtitle,
    this.color,
    this.onTap,
  );
}

// Logout Confirmation Sheet

class _LogoutConfirmationSheet extends StatelessWidget {
  const _LogoutConfirmationSheet({
    required this.controller,
  });

  final MoreController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isLoggingOut = controller.isLoggingOut.value;

      return PopScope(
        canPop: !isLoggingOut,
        child: SafeArea(
          top: false,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCE1EA),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFEEEE),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.logout_rounded,
                      color: Color(0xFFDC3545),
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Log out of your account?',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.sectionHeading.copyWith(
                      color: _LogoutColors.navy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You will be signed out and returned to the login screen. '
                    'Your data stays safe on the server.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _LoggedInAccountCard(
                    controller: controller,
                  ),
                  if (controller.logoutErrorMessage.value.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        controller.logoutErrorMessage.value,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cancelButton = OutlinedButton(
                        onPressed: isLoggingOut
                            ? null
                            : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _LogoutColors.navy,
                          minimumSize: const Size.fromHeight(52),
                          side: const BorderSide(
                            color: Color(0xFFCBD5E1),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: AppTextStyles.button.copyWith(
                            color: _LogoutColors.navy,
                          ),
                        ),
                      );

                      final logoutButton = ElevatedButton(
                        onPressed: isLoggingOut
                            ? null
                            : controller.logout,
                        style: ElevatedButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: const Color(0xFFDC3545),
                          minimumSize: const Size.fromHeight(52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: isLoggingOut
                            ? const SizedBox(
                                width: 19,
                                height: 19,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                'Logout',
                                style: AppTextStyles.button,
                              ),
                      );

                      if (constraints.maxWidth < 340) {
                        return Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.stretch,
                          children: [
                            cancelButton,
                            const SizedBox(height: 10),
                            logoutButton,
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(child: cancelButton),
                          const SizedBox(width: 12),
                          Expanded(child: logoutButton),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _LogoutColors {
  static const Color navy = Color(0xFF172554);
}

// Logged In Account Card

class _LoggedInAccountCard extends StatelessWidget {
  const _LoggedInAccountCard({
    required this.controller,
  });

  final MoreController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final name = controller.name.trim();
      final email = controller.email.trim();

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F7FC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFFE5EAF2),
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: const Color(0xFFE9E8FF),
              child: Text(
                controller.initials,
                style: AppTextStyles.title.copyWith(
                  color: const Color(0xFF5145CD),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name.isEmpty ? 'Name not available' : name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.label.copyWith(
                      color: const Color(0xFF172554),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    email.isEmpty ? 'Email not available' : email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: const Color(0xFF8993A6),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}
