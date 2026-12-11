import 'package:get/get.dart';

import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';

class EmployeeDetailController extends GetxController {
  final _repo = Get.find<AdminRepository>();
  final int id = Get.arguments as int;

  final loading = true.obs;
  final error = RxnString();
  final data = <String, dynamic>{}.obs;
  final history = <Map<String, dynamic>>[].obs;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    loading.value = true;
    error.value = null;
    try {
      data.assignAll(await _repo.employee(id));
    } catch (e) {
      error.value = errorMessage(e);
    }
    try {
      history.assignAll(await _repo.employeeAttendance(id));
    } catch (_) {
      history.clear();
    }
    loading.value = false;
  }
}
