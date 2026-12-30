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

  static const Color _navy = AppColors.primary;
  static const Color _purple = AppColors.secondary;
  static const Color _background = AppColors.background;
  static const Color _border = AppColors.surfaceBorder;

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
                AppColors.secondary,
                () => Get.toNamed(EmployeeManagementRoutes.employees),
              ),
              _Item(
                Icons.business_rounded,
                'Branches',
                'Manage your branches',
                AppColors.accent,
                () => Get.toNamed(Routes.branches),
              ),
              _Item(
                Icons.apartment_rounded,
                'Departments',
                'Teams and departments',
                AppColors.avatarPurple,
                () => Get.toNamed(Routes.departments),
              ),
              _Item(
                Icons.badge_rounded,
                'Designations',
                'Roles and designations',
                AppColors.warning,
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
                AppColors.insightShiftIcon,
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
              Text(
                'Menu',
                style: AppTextStyles.screenTitle.copyWith(color: _navy),
              ),
            ],
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _showLogoutConfirmation(context),
          icon: const Icon(Icons.logout_rounded, size: 17),
          label: Text(
            'Logout',
            style: AppTextStyles.textButton,
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.error,
            backgroundColor: AppColors.surface,
            side: const BorderSide(
              color: AppColors.leaveRejectedBackground,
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
            AppColors.primaryDark,
            AppColors.secondaryDark,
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
              color: AppColors.surface.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.surface.withValues(alpha: 0.30),
              ),
            ),
            child: Obx(
              () => Text(
                controller.initials,
                style: AppTextStyles.title.copyWith(color: AppColors.surface),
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
                  style: AppTextStyles.status.copyWith(
                    color: AppColors.employeeMenuGradientText,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 5),
                Obx(
                  () => Text(
                    controller.name.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.cardTitle.copyWith(
                      color: AppColors.surface,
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
                      color: AppColors.employeeMenuGradientText,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.verified_user_rounded,
            color: AppColors.employeeMenuGradientText,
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
                AppColors.primaryBlue,
                size: 49,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR ORGANIZATION',
                      style: AppTextStyles.status.copyWith(
                        letterSpacing: 1.1,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      controller.orgName.isEmpty ? '-' : controller.orgName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title.copyWith(color: _navy),
                    ),
                  ],
                ),
              ),
              AnimatedRotation(
                turns: controller.orgExpanded.value ? 0.5 : 0,
                duration: const Duration(milliseconds: 250),
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.textSecondary,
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
              color: AppColors.transparent,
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
                              style: AppTextStyles.title.copyWith(color: _navy),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              items[i].subtitle,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.employeeMutedText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 29,
                        height: 29,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 13,
                          color: AppColors.muted,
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
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: _border,
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.035),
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
      backgroundColor: AppColors.transparent,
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
              color: AppColors.surface,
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
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: AppColors.errorBackground,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.logout_rounded,
                      color: AppColors.error,
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Log out of your account?',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.sectionHeading.copyWith(
                      color: AppColors.primary,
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
                          foregroundColor: AppColors.primary,
                          minimumSize: const Size.fromHeight(52),
                          side: const BorderSide(
                            color: AppColors.sidebarText,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: AppTextStyles.button.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      );

                      final logoutButton = ElevatedButton(
                        onPressed: isLoggingOut ? null : controller.logout,
                        style: ElevatedButton.styleFrom(
                          foregroundColor: AppColors.surface,
                          backgroundColor: AppColors.error,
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
                                  color: AppColors.surface,
                                ),
                              )
                            : Text(
                                'Logout',
                                style: AppTextStyles.button,
                              ),
                      );

                      if (constraints.maxWidth < 340) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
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
          color: AppColors.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.surfaceBorder,
          ),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: AppColors.secondarySoft,
              child: Text(
                controller.initials,
                style: AppTextStyles.title.copyWith(
                  color: AppColors.secondary,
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
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    email.isEmpty ? 'Email not available' : email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.employeeMutedText,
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
