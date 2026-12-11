import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../base/base_list_controller.dart';
import '../theme/app_dimensions.dart';
import 'state_views.dart';

/// Loading / error / empty / pull-to-refresh ellam handle pannum reusable list.
class ListStateView extends StatelessWidget {
  final BaseListController controller;
  final Widget Function(Map<String, dynamic> item) itemBuilder;
  final String emptyTitle;
  final IconData emptyIcon;
  final EdgeInsets padding;

  const ListStateView({
    super.key,
    required this.controller,
    required this.itemBuilder,
    required this.emptyTitle,
    this.emptyIcon = Icons.inbox_outlined,
    this.padding = const EdgeInsets.fromLTRB(
      AppDimensions.pagePadding,
      8,
      AppDimensions.pagePadding,
      AppDimensions.pagePadding,
    ),
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isLoading = controller.loading.value;
      final err = controller.error.value;
      final data = controller.visible;
      final hasItems = controller.items.isNotEmpty;

      if (isLoading && !hasItems) return const LoadingView();
      if (err != null && !hasItems) {
        return ErrorState(message: err, onRetry: controller.load);
      }
      if (data.isEmpty) {
        return RefreshIndicator(
          onRefresh: controller.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const SizedBox(height: 64),
              EmptyState(icon: emptyIcon, title: emptyTitle),
            ],
          ),
        );
      }
      return RefreshIndicator(
        onRefresh: controller.load,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: padding,
          itemCount: data.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) => itemBuilder(data[i]),
        ),
      );
    });
  }
}
