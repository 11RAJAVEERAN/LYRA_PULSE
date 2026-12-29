import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../controllers/employee_profile_controller.dart';
import 'employee_profile_tabs.dart';

// Controller displayValue() keys.
const String _phoneKey = 'phone_number';
const String _emailKey = 'email';

TextStyle _inter(double size, FontWeight weight, Color color) =>
    GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color);

Color get _muted => AppColors.textPrimary.withValues(alpha: 0.55);

class EmployeeProfileView extends GetView<EmployeeProfileController> {
  const EmployeeProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 76,
        titleSpacing: 0,
        title: Obx(_buildTitle),
        actions: [Obx(_buildActions)],
      ),
      body: SafeArea(top: false, child: Obx(_buildBody)),
    );
  }

  Widget _buildTitle() {
    final profile = controller.profile.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Employee',
          style: _inter(22, FontWeight.w700, AppColors.textPrimary),
        ),
        if (profile != null)
          Text(
            '${controller.displayValue('name') ?? ''} · Emp ${profile.id}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _inter(13, FontWeight.w400, _muted),
          ),
      ],
    );
  }

  Widget _buildActions() {
    final isEditing = controller.isEditing.value;
    final isSaving = controller.isSaving.value;
    final isRefreshing = controller.isRefreshing.value;
    final hasProfile = controller.profile.value != null;

    final buttonStyle = FilledButton.styleFrom(
      backgroundColor: AppColors.primary,
      minimumSize: const Size(0, 42),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
    );

    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isEditing) ...[
            TextButton(
              onPressed: isSaving ? null : controller.cancelEditing,
              child: Text(
                'Cancel',
                style: _inter(14, FontWeight.w600, _muted),
              ),
            ),
            const SizedBox(width: 4),
            FilledButton(
              style: buttonStyle,
              onPressed: isSaving ? null : controller.saveProfile,
              child: isSaving ? const _Spinner() : const Text('Save'),
            ),
          ] else ...[
            IconButton(
              tooltip: 'Refresh profile',
              onPressed:
                  isRefreshing || isSaving ? null : controller.refreshProfile,
              icon: isRefreshing
                  ? const _Spinner()
                  : const Icon(Icons.refresh),
            ),
            FilledButton.icon(
              style: buttonStyle,
              onPressed: hasProfile ? controller.beginEditing : null,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody() {
    final profile = controller.profile.value;

    if (profile == null && controller.isLoading.value) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.secondary),
      );
    }
    if (profile == null) {
      return _LoadError(
        message: controller.errorMessage.value.isEmpty
            ? 'Employee profile is not available.'
            : controller.errorMessage.value,
        onRetry: controller.hasValidEmployeeId ? controller.loadProfile : null,
      );
    }

    final saveError = controller.saveErrorMessage.value;
    final refreshError = controller.refreshErrorMessage.value;
    final isRefreshing = controller.isRefreshing.value;

    final header = _ProfileCard(
      name: controller.displayValue('name') ?? '',
      designation: controller.designationName ?? '-',
      employeeId: '${profile.id}',
      status: controller.statusLabel ?? '-',
      phone: controller.displayValue(_phoneKey) ?? '',
      email: controller.displayValue(_emailKey) ?? '',
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    if (saveError.isNotEmpty && refreshError.isEmpty)
                      _Banner(
                        message: saveError,
                        background: AppColors.errorBackground,
                        foreground: AppColors.errorDark,
                      ),
                    if (refreshError.isNotEmpty)
                      _Banner(
                        message: refreshError,
                        background: AppColors.warningBackground,
                        foreground: AppColors.warningDark,
                        onRetry:
                            isRefreshing ? null : controller.refreshProfile,
                        showRetry: true,
                      ),
                    header,
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ],
            body: const EmployeeProfileTabs(),
          ),
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.name,
    required this.designation,
    required this.employeeId,
    required this.status,
    required this.phone,
    required this.email,
  });

  final String name;
  final String designation;
  final String employeeId;
  final String status;
  final String phone;
  final String email;

  Future<void> _open(Uri uri, String value) async {
    final opened = await launchUrl(uri);
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: value));
      Get.snackbar('Copied', value, snackPosition: SnackPosition.BOTTOM);
    }
  }

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final canCall = phone.contains(RegExp(r'\d'));
    final canEmail = email.contains('@');
    final isActive = status.trim().toLowerCase() == 'active';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: AppColors.secondary,
                child: Text(
                  initial,
                  style: _inter(22, FontWeight.w700, AppColors.surface),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style:
                          _inter(20, FontWeight.w700, AppColors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      designation,
                      style: _inter(14, FontWeight.w400, _muted),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _Chip(
                          label: 'Emp $employeeId',
                          background: AppColors.background,
                          foreground: AppColors.textPrimary,
                        ),
                        _Chip(
                          label: status,
                          background: isActive
                              ? AppColors.successBackground
                              : AppColors.warningBackground,
                          foreground: isActive
                              ? AppColors.successDark
                              : AppColors.warningDark,
                          showDot: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _ContactButton(
                  icon: Icons.call_outlined,
                  label: 'Call',
                  onPressed: canCall
                      ? () => _open(Uri(scheme: 'tel', path: phone), phone)
                      : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ContactButton(
                  icon: Icons.mail_outline,
                  label: 'Email',
                  onPressed: canEmail
                      ? () => _open(Uri(scheme: 'mailto', path: email), email)
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.background,
    required this.foreground,
    this.showDot = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Icon(Icons.circle, size: 7, color: foreground),
            const SizedBox(width: 6),
          ],
          Text(label, style: _inter(12, FontWeight.w600, foreground)),
        ],
      ),
    );
  }
}

class _ContactButton extends StatelessWidget {
  const _ContactButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      icon: Icon(icon, size: 19, color: AppColors.primary),
      label: Text(label),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.message,
    required this.background,
    required this.foreground,
    this.onRetry,
    this.showRetry = false,
  });

  final String message;
  final Color background;
  final Color foreground;
  final VoidCallback? onRetry;
  final bool showRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: _inter(12, FontWeight.w500, foreground),
            ),
          ),
          if (showRetry)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 42,
              color: AppColors.error,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: _inter(14, FontWeight.w400, AppColors.textPrimary),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}