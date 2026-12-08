import 'package:get/get.dart';

import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';

class EmployeesController extends GetxController {
  final _repo = Get.find<AdminRepository>();
  final loading = true.obs;
  final items = <Map<String, dynamic>>[].obs;
  String _search = '';

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    loading.value = true;
    try {
      items.value = await _repo.employees(search: _search);
    } catch (e) {
      showError(e);
    } finally {
      loading.value = false;
    }
  }

  void search(String q) {
    _search = q;
    load();
  }
}
