import 'package:get/get.dart';

import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';
import '../../routes/app_routes.dart';

class MoreController extends GetxController {
  final _repo = Get.find<AdminRepository>();
  final admin = <String, dynamic>{}.obs;
  final orgExpanded = false.obs;
  final isLoggingOut = false.obs;
  final logoutErrorMessage = ''.obs;

  String get name {
    final fullName = '${pick(admin, ['full_name', 'name'], '')}'.trim();
    if (fullName.isNotEmpty) return fullName;
    final firstName = '${admin['first_name'] ?? ''}'.trim();
    final lastName = '${admin['last_name'] ?? ''}'.trim();
    final combined = '$firstName $lastName'.trim();
    return combined.isEmpty ? 'Admin' : combined;
  }

  String get email => '${pick(admin, ['email'], '')}';
  String get subtitle =>
      '${pick(admin, ['role', 'user_type', 'email', 'phone'], '')}';
  String get orgName => '${pick(admin, [
        'organization',
        'organization_name',
        'org_name',
        'company'
      ], '')}';
  String get idText => '${pick(admin, ['employee_id', 'emp_id', 'id'], '')}';

  String get initials {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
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

  Future<void> logout() async {
    if (isLoggingOut.value) return;
    isLoggingOut.value = true;
    logoutErrorMessage.value = '';
    try {
      await _repo.logout();
      Get.back();
      Get.offAllNamed(Routes.login);
    } catch (_) {
      logoutErrorMessage.value =
          'Logout could not be completed. Please try again.';
    } finally {
      isLoggingOut.value = false;
    }
  }
}
