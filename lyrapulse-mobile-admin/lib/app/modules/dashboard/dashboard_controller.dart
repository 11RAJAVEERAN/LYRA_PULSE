import 'package:get/get.dart';

import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';

class DashboardController extends GetxController {
  final _repo = Get.find<AdminRepository>();
  final tabIndex = 0.obs;
  final loading = true.obs;
  final summary = <String, dynamic>{}.obs;
  final admin = <String, dynamic>{}.obs;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    loading.value = true;
    try {
      admin.value = await _repo.me();
      summary.value = await _repo.attendanceSummary();
    } catch (e) {
      showError(e);
    } finally {
      loading.value = false;
    }
  }
}
