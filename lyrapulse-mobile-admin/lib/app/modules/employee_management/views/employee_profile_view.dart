import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../controllers/employee_profile_controller.dart';
import '../widgets/employee_profile_header.dart';
import 'employee_profile_tabs.dart';

class EmployeeProfileView extends GetView<EmployeeProfileController> {
  const EmployeeProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        title: Text('Employee Profile', style: AppTextStyles.title),
        actions: [
          Obx(
            () => IconButton(
              tooltip: 'Refresh profile',
              onPressed: controller.isEditing.value ||
                      controller.isRefreshing.value ||
                      controller.isSaving.value
                  ? null
                  : controller.refreshProfile,
              icon: controller.isRefreshing.value
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
          ),
          Obx(() {
            if (controller.isEditing.value) {
              return TextButton(
                onPressed:
                    controller.isSaving.value ? null : controller.cancelEditing,
                child: const Text('Cancel'),
              );
            }
            return TextButton.icon(
              onPressed: controller.profile.value == null
                  ? null
                  : controller.beginEditing,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit'),
            );
          }),
          Obx(() {
            if (!controller.isEditing.value) {
              return const SizedBox(width: 8);
            }
            return Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(
                onPressed:
                    controller.isSaving.value ? null : controller.saveProfile,
                child: controller.isSaving.value
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save'),
              ),
            );
          }),
        ],
      ),
      body: Obx(() {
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

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                children: [
                  if (controller.saveErrorMessage.value.isNotEmpty &&
                      controller.refreshErrorMessage.value.isEmpty)
                    _SaveError(message: controller.saveErrorMessage.value),
                  if (controller.refreshErrorMessage.value.isNotEmpty)
                    _RefreshError(
                      message: controller.refreshErrorMessage.value,
                      isRefreshing: controller.isRefreshing.value,
                      onRetry: controller.refreshProfile,
                    ),
                  EmployeeProfileHeader(
                    name: controller.displayValue('name'),
                    designation: controller.designationName,
                    employeeId: '${profile.id}',
                    status: controller.statusLabel,
                  ),
                  const SizedBox(height: 16),
                  const Expanded(child: EmployeeProfileTabs()),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _SaveError extends StatelessWidget {
  const _SaveError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.errorBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: AppTextStyles.bodySmall.copyWith(
          color: AppColors.errorDark,
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({
    required this.message,
    required this.onRetry,
  });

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
              style: AppTextStyles.body,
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

class _RefreshError extends StatelessWidget {
  const _RefreshError({
    required this.message,
    required this.isRefreshing,
    required this.onRetry,
  });

  final String message;
  final bool isRefreshing;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warningBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.warningDark,
              ),
            ),
          ),
          TextButton(
            onPressed: isRefreshing ? null : onRetry,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
