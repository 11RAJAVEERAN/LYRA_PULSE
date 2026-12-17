import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'models/approval_item_model.dart';
import 'services/approvals_service.dart';
import 'widgets/reject_reason_sheet.dart';
import '../../core/theme/app_colors.dart';

class ApprovalsController extends GetxController
    with GetSingleTickerProviderStateMixin, WidgetsBindingObserver {
  ApprovalsController(this._service);
  final ApprovalsService _service;

  late final TabController tabController;
  final currentTab = 0.obs;
  int _lastIndex = 0;

  final selectedType = ApprovalType.all.obs;
  final searchQuery = ''.obs;
  final isLoading = false.obs;
  final errorMessage = RxnString();
  final items = <ApprovalItem>[].obs;
  final busyIds = <int>{}.obs;

  /// null = date filter illa (ella requests-um varum).
  final Rx<DateTimeRange?> dateRange = Rx<DateTimeRange?>(null);

  Timer? _debounce;
  Timer? _poller;

  ApprovalStatus get currentStatus => ApprovalStatus.values[currentTab.value];

  @override
  void onInit() {
    super.onInit();
    tabController =
        TabController(length: ApprovalStatus.values.length, vsync: this);
    tabController.addListener(() {
      if (tabController.indexIsChanging) return;
      if (_lastIndex == tabController.index) return;
      _lastIndex = tabController.index;
      currentTab.value = tabController.index;
      load();
    });
    WidgetsBinding.instance.addObserver(this);
    load();
    // Employee app-la irundhu pudhu request vandha, 30 sec-ku oru thadava
    // thaanaa refresh aagum (push notification varra varaikkum).
    _poller = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!isLoading.value && busyIds.isEmpty) load(silent: true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) load(silent: true);
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _poller?.cancel();
    _debounce?.cancel();
    tabController.dispose();
    super.onClose();
  }

  // ---------------- data ----------------
  Future<void> load({bool silent = false}) async {
    final tabAtStart = currentTab.value;
    if (!silent) {
      isLoading.value = true;
      errorMessage.value = null;
      items.clear();
    }
    try {
      final result = await _service.fetchLeaveApprovals(
        status: currentStatus,
        start: dateRange.value?.start,
        end: dateRange.value?.end,
      );
      if (tabAtStart != currentTab.value) return; // tab maarirchu
      items.assignAll(result);
      errorMessage.value = null;
    } on ApprovalsException catch (e) {
      errorMessage.value = e.message;
    } finally {
      if (!silent) isLoading.value = false;
    }
  }

  void clearDateRange() {
    dateRange.value = null;
    load();
  }

  List<ApprovalItem> get visibleItems {
    final type = selectedType.value;
    final q = searchQuery.value.trim().toLowerCase();
    return items.where((e) {
      final typeOk = type == ApprovalType.all || e.type == type;
      final searchOk = q.isEmpty ||
          e.employeeName.toLowerCase().contains(q) ||
          e.employeeCode.toLowerCase().contains(q);
      return typeOk && searchOk;
    }).toList();
  }

  int countFor(ApprovalType type) {
    if (type == ApprovalType.all) return items.length;
    return items.where((e) => e.type == type).length;
  }

  // ---------------- filters ----------------
  void selectType(ApprovalType type) => selectedType.value = type;

  void onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      searchQuery.value = value;
    });
  }

  Future<void> pickDateRange(BuildContext context) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: dateRange.value ??
          DateTimeRange(
            start: DateTime.now().subtract(const Duration(days: 30)),
            end: DateTime.now().add(const Duration(days: 30)),
          ),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme:
              Theme.of(ctx).colorScheme.copyWith(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      dateRange.value = picked;
      load();
    }
  }

  // ---------------- actions ----------------
  Future<void> approve(ApprovalItem item) async {
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Approve request?'),
        content:
            Text('${item.employeeName} - ${item.title} (${item.dateLabel})'),
        actions: [
          TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Get.back(result: true),
              child: const Text('Approve')),
        ],
      ),
    );
    if (ok != true) return;
    await _act(item, () => _service.approveLeave(item.id), 'Request approved');
  }

  Future<void> reject(ApprovalItem item) async {
    final reason = await Get.bottomSheet<String>(
      const RejectReasonSheet(),
      isScrollControlled: true,
      backgroundColor: AppColors.transparent,
    );
    if (reason == null || reason.trim().isEmpty) return;
    await _act(item, () => _service.rejectLeave(item.id, reason.trim()),
        'Request rejected');
  }

  Future<void> _act(
      ApprovalItem item, Future<void> Function() call, String okMsg) async {
    busyIds.add(item.id);
    try {
      await call();
      await load();
      Get.snackbar('Done', okMsg,
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(16));
    } on ApprovalsException catch (e) {
      Get.snackbar('Failed', e.message,
          snackPosition: SnackPosition.BOTTOM,
          margin: const EdgeInsets.all(16));
    } finally {
      busyIds.remove(item.id);
    }
  }
}
