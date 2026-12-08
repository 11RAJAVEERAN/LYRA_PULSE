import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/storage/token_storage.dart';
import '../../data/repositories/admin_repository.dart';
import '../../routes/app_routes.dart';

class SplashView extends StatefulWidget {
  const SplashView({super.key});
  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> {
  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    await Future.delayed(const Duration(milliseconds: 600));
    final tokens = Get.find<TokenStorage>();
    if (!tokens.hasToken) return Get.offAllNamed(Routes.login);
    try {
      await Get.find<AdminRepository>().me();
      Get.offAllNamed(Routes.dashboard);
    } catch (_) {
      Get.offAllNamed(Routes.login);
    }
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
}
