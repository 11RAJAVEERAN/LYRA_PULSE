import 'package:get/get.dart';

import '../../core/storage/token_storage.dart';
import '../../data/repositories/admin_repository.dart';
import '../../routes/app_routes.dart';

class SplashController extends GetxController {
  @override
  void onReady() {
    super.onReady();
    _check();
  }

  Future<void> _check() async {
    await Future.delayed(const Duration(milliseconds: 900));
    if (!Get.find<TokenStorage>().hasToken) {
      return Get.offAllNamed(Routes.login);
    }
    try {
      await Get.find<AdminRepository>().me();
      Get.offAllNamed(Routes.main);
    } catch (_) {
      Get.offAllNamed(Routes.login);
    }
  }
}
