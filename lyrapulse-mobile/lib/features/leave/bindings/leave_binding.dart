import 'package:get/get.dart';

import '../controllers/leave_controller.dart';
import '../services/leave_service.dart';
import '../../../data/providers/api_provider.dart';

class LeaveBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<LeaveService>()) {
      Get.put<LeaveService>(
        LeaveService(Get.find<ApiProvider>()),
        permanent: true,
      );
    }

    if (!Get.isRegistered<LeaveController>()) {
      Get.lazyPut<LeaveController>(
        () => LeaveController(),
        fenix: true,
      );
    }
  }
}
