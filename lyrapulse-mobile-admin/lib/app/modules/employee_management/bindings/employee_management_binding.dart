import 'package:get/get.dart';

import '../../../core/network/api_client.dart';
import '../controllers/add_employee_controller.dart';
import '../controllers/employee_insights_controller.dart';
import '../controllers/employee_list_controller.dart';
import '../controllers/employee_menu_controller.dart';
import '../controllers/employee_profile_controller.dart';
import '../services/employee_management_api.dart';

class EmployeeManagementBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<EmployeeManagementApi>()) {
      Get.lazyPut<EmployeeManagementApi>(
        () => EmployeeManagementApi(Get.find<ApiClient>().dio),
        fenix: true,
      );
    }

    if (!Get.isRegistered<EmployeeMenuController>()) {
      Get.lazyPut<EmployeeMenuController>(
        () => EmployeeMenuController(),
      );
    }

    if (!Get.isRegistered<EmployeeListController>()) {
      Get.lazyPut<EmployeeListController>(
        () => EmployeeListController(Get.find<EmployeeManagementApi>()),
      );
    }

    if (!Get.isRegistered<EmployeeInsightsController>()) {
      Get.lazyPut<EmployeeInsightsController>(
        () => EmployeeInsightsController(
          Get.find<EmployeeManagementApi>(),
        ),
      );
    }

    if (!Get.isRegistered<AddEmployeeController>()) {
      Get.lazyPut<AddEmployeeController>(
        () => AddEmployeeController(Get.find<EmployeeManagementApi>()),
      );
    }

    if (!Get.isRegistered<EmployeeProfileController>()) {
      Get.lazyPut<EmployeeProfileController>(
        () => EmployeeProfileController(
          Get.find<EmployeeManagementApi>(),
        ),
      );
    }
  }
}
