import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../home/home_controller.dart';

class MainController extends GetxController with WidgetsBindingObserver {
  final tabIndex = 0.obs;
  Timer? _homeRefreshTimer;

  @override
  void onReady() {
    super.onReady();
    WidgetsBinding.instance.addObserver(this);
    _syncHomeRefresh();
  }

  void changeTab(int i) {
    tabIndex.value = i;
    _syncHomeRefresh();
    if (i == 0) _refreshHome();
  }

  void _syncHomeRefresh() {
    _homeRefreshTimer?.cancel();
    _homeRefreshTimer = null;
    if (tabIndex.value != 0) return;

    _homeRefreshTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _refreshHome(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && tabIndex.value == 0) {
      _refreshHome();
    }
  }

  void _refreshHome() {
    if (Get.isRegistered<HomeController>()) {
      unawaited(Get.find<HomeController>().refreshAttendance());
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _homeRefreshTimer?.cancel();
    super.onClose();
  }
}
