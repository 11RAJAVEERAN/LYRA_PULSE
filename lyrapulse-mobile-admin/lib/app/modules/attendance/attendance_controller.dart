import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';

class AttendanceController extends GetxController {
  final _repo = Get.find<AdminRepository>();
  final loading = true.obs;
  final items = <Map<String, dynamic>>[].obs;
  final date = DateTime.now().obs;

  String get dateStr => DateFormat('yyyy-MM-dd').format(date.value);

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    loading.value = true;
    try {
      items.value = await _repo.attendanceList(date: dateStr);
    } catch (e) {
      showError(e);
    } finally {
      loading.value = false;
    }
  }

  void setDate(DateTime d) {
    date.value = d;
    load();
  }
}
