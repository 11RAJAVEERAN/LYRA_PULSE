import 'package:get/get.dart';

import '../core/network/api_client.dart';
import '../core/storage/token_storage.dart';
import '../data/repositories/admin_repository.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    Get.put(TokenStorage(), permanent: true);
    Get.put(ApiClient(Get.find()), permanent: true);
    Get.put(AdminRepository(Get.find(), Get.find()), permanent: true);
  }
}
