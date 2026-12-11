import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';
import '../../routes/app_routes.dart';

class MoreController extends GetxController {
  final _repo = Get.find<AdminRepository>();
  final admin = <String, dynamic>{}.obs;

  String get name => '${pick(admin, ['name', 'full_name', 'first_name', 'email', 'phone', 'identifier'], 'Admin')}';
  String get subtitle => '${pick(admin, ['role', 'user_type', 'email', 'phone'], '')}';

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  Future<void> _load() async {
    try {
      admin.assignAll(await _repo.me());
    } catch (_) {}
  }

  void confirmLogout() {
    Get.dialog(AlertDialog(
      title: const Text('Logout'),
      content: const Text('Are you sure you want to logout?'),
      actions: [
        TextButton(onPressed: Get.back, child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(
              minimumSize: const Size(90, 42),
              backgroundColor: const Color(0xFFDC2626)),
          onPressed: () async {
            Get.back();
            await _repo.logout();
            Get.offAllNamed(Routes.login);
          },
          child: const Text('Logout'),
        ),
      ],
    ));
  }
}
