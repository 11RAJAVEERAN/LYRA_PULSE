import 'package:get/get.dart';

import '../../data/repositories/admin_repository.dart';
import '../utils/helpers.dart';

/// Ella list screens-um idhai extend pannum: loading, error, search, refresh ellam ready.
abstract class BaseListController extends GetxController {
  final repo = Get.find<AdminRepository>();
  final loading = true.obs;
  final error = RxnString();
  final items = <Map<String, dynamic>>[].obs;
  final query = ''.obs;

  Future<List<Map<String, dynamic>>> fetch();

  /// Extra filter (example: status chips). Override pannalam.
  bool filter(Map<String, dynamic> e) => true;

  List<Map<String, dynamic>> get visible {
    final q = query.value.trim().toLowerCase();
    return items
        .where((e) => filter(e) && (q.isEmpty || _matches(e, q)))
        .toList();
  }

  bool _matches(Map<String, dynamic> e, String q) {
    if (personName(e).toLowerCase().contains(q)) return true;
    return e.values.any(
        (v) => (v is String || v is num) && '$v'.toLowerCase().contains(q));
  }

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    loading.value = true;
    error.value = null;
    try {
      items.assignAll(await fetch());
    } catch (e) {
      error.value = errorMessage(e);
    } finally {
      loading.value = false;
    }
  }
}
