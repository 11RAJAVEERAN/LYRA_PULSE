import 'package:get/get.dart';

import '../../core/network/api_client.dart';
import 'approvals_controller.dart';
import 'services/approvals_service.dart';

class ApprovalsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ApprovalsService>(
      () => ApprovalsService(Get.find<ApiClient>().dio),
      fenix: true,
    );
    Get.lazyPut<ApprovalsController>(
      () => ApprovalsController(Get.find<ApprovalsService>()),
      fenix: true,
    );
  }
}
