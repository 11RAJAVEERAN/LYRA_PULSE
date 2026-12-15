import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';
import '../../routes/app_routes.dart';

class MoreController extends GetxController {
  final _repo = Get.find<AdminRepository>();
  final admin = <String, dynamic>{}.obs;
  final orgExpanded = false.obs;

  String get name => '${pick(admin, ['name', 'full_name', 'first_name', 'email', 'phone', 'identifier'], 'Admin')}';
  String get subtitle => '${pick(admin, ['role', 'user_type', 'email', 'phone'], '')}';
  String get orgName => '${pick(admin, ['organization', 'organization_name', 'org_name', 'company'], '')}';
  String get idText => '${pick(admin, ['employee_id', 'emp_id', 'id'], '')}';

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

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

  void toggleOrg() => orgExpanded.toggle();

  void confirmLogout() {
    Get.dialog(AlertDialog(
      title: const Text('Logout'),
      content: const Text('Are you sure you want to logout?'),
      actions: [
        TextButton(onPressed: Get.back, child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(
              minimumSize: const Size(90, 42),
              backgroundColor: AppColors.danger),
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