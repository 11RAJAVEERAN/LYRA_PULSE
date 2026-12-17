import 'package:get/get.dart';

import '../employee_management_routes.dart';

class EmployeeMenuController extends GetxController {
  final organizationName = 'Organization'.obs;
  final adminName = 'Admin'.obs;

  void openEmployees() => Get.toNamed(EmployeeManagementRoutes.employees);

  void showNotConnected(String title) {
    Get.snackbar(
      title,
      'இந்த screen-க்கு API / route இணைக்கப்படவில்லை.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }
}
