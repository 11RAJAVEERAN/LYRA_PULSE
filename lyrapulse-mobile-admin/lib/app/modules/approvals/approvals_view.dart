import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';

import 'approvals_controller.dart';
import 'models/approval_item_model.dart';
import 'widgets/approval_card.dart';
import 'widgets/approval_filter_chips.dart';
import 'widgets/approvals_empty_state.dart';
import 'widgets/approvals_error_view.dart';
import 'widgets/approvals_loading.dart';
import '../../core/theme/app_text_styles.dart';

class ApprovalsView extends GetView<ApprovalsController> {
  const ApprovalsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Approval Requests',
                  style: AppTextStyles.screenTitle,
                ),
              ),
            ),
            TabBar(
              controller: controller.tabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              dividerColor: AppColors.border,
              labelStyle: AppTextStyles.tab
                  .copyWith(fontWeight: AppTextStyles.weightSemiBold),
              unselectedLabelStyle: AppTextStyles.tab,
              tabs:
                  ApprovalStatus.values.map((s) => Tab(text: s.label)).toList(),
            ),
            const SizedBox(height: 14),
            const ApprovalFilterChips(),
            const SizedBox(height: 12),
            _SearchRow(controller: controller),
            const SizedBox(height: 8),
            Expanded(child: Obx(() => _buildBody(context))),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final type = controller.selectedType.value;
    final tab = controller.currentTab.value;
    final loading = controller.isLoading.value;
    final error = controller.errorMessage.value;
    final list = controller.visibleItems;
    final busy = controller.busyIds.toSet();

    if (!type.hasApi) {
      return ApprovalsEmptyState(
        icon: Icons.construction_outlined,
        title: 'Coming soon',
        subtitle: '${type.label} approvals are not available yet.',
      );
    }
    if (loading) return const ApprovalsLoading();
    if (error != null) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: controller.load,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child:
                  ApprovalsErrorView(message: error, onRetry: controller.load),
            ),
          ),
        ),
      );
    }
    if (list.isEmpty) {
      final f = DateFormat('d MMM');
      final r = controller.dateRange.value;
      const titles = [
        'Nothing waiting on you',
        'No approved requests',
        'No rejected requests'
      ];
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: controller.load,
        child: LayoutBuilder(
          builder: (ctx, c) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: c.maxHeight,
              child: ApprovalsEmptyState(
                title: titles[tab],
                subtitle: r == null
                    ? 'Pull down to refresh. New requests from employees will show up here.'
                    : 'Nothing between ${f.format(r.start)} and ${f.format(r.end)}.',
                actionLabel: r == null ? 'Refresh' : 'Clear date range',
                onAction: () =>
                    r == null ? controller.load() : controller.clearDateRange(),
              ),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: controller.load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) {
          final item = list[i];
          return ApprovalCard(
            item: item,
            isBusy: busy.contains(item.id),
            onApprove: () => controller.approve(item),
            onReject: () => controller.reject(item),
          );
        },
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({required this.controller});
  final ApprovalsController controller;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
              ),
              child: TextField(
                onChanged: controller.onSearchChanged,
                style: AppTextStyles.body,
                decoration: InputDecoration(
                  hintText: 'Search Employee',
                  hintStyle: AppTextStyles.bodySmall,
                  prefixIcon:
                      const Icon(Icons.search, color: AppColors.textSecondary),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => controller.pickDateRange(context),
              child: const SizedBox(
                width: 52,
                height: 52,
                child: Icon(Icons.edit_calendar_outlined,
                    color: AppColors.textPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
