
import 'package:get/get.dart';

import '../../core/network/api_client.dart';
import '../approvals/approvals_controller.dart';
import '../approvals/services/approvals_service.dart';
import '../employees/employees_controller.dart';
import '../home/home_controller.dart';
import '../menu/menu_controller.dart';
import 'main_controller.dart';

class MainBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<MainController>(
      () => MainController(),
    );

    Get.lazyPut<HomeController>(
      () => HomeController(),
    );

    Get.lazyPut<EmployeesController>(
      () => EmployeesController(),
    );

    // Approvals Service
    Get.lazyPut<ApprovalsService>(
      () => ApprovalsService(
        Get.find<ApiClient>().dio,
      ),
    );

    // Approvals Controller
    Get.lazyPut<ApprovalsController>(
      () => ApprovalsController(
        Get.find<ApprovalsService>(),
      ),
    );

    Get.lazyPut<MoreController>(
      () => MoreController(),
    );
  }
}
