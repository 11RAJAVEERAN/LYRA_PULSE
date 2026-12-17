import 'package:get/get.dart';

import '../employee_management_routes.dart';
import '../models/employee_model.dart';
import '../services/employee_management_api.dart';

class EmployeeListController extends GetxController {
  EmployeeListController(this._api);

  final EmployeeManagementApi _api;
  final employees = <EmployeeModel>[].obs;
  final isLoading = false.obs;
  final errorMessage = ''.obs;
  final searchText = ''.obs;

  List<EmployeeModel> get filteredEmployees {
    final q = searchText.value.trim().toLowerCase();
    if (q.isEmpty) return employees;
    return employees
        .where((e) =>
            e.name.toLowerCase().contains(q) ||
            e.employeeCode.toLowerCase().contains(q) ||
            e.designation.toLowerCase().contains(q))
        .toList();
  }

  @override
  void onInit() {
    super.onInit();
    loadEmployees();
  }

  Future<void> loadEmployees() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      final raw = await _api.getEmployees();
      employees.assignAll(_extractList(raw).map(EmployeeModel.fromJson));
    } catch (e) {
      errorMessage.value = 'Unable to load employees. Please check connection.';
    } finally {
      isLoading.value = false;
    }
  }

  void openInsights(EmployeeModel employee) {
    if (employee.id <= 0) {
      Get.snackbar(
          'Employee ID missing', 'API response-ல் valid employee id இல்லை.');
      return;
    }
    Get.toNamed(EmployeeManagementRoutes.insights, arguments: employee);
  }

  List<Map<String, dynamic>> _extractList(dynamic response) {
    dynamic value = response;
    if (value is Map) {
      value = value['data'] ?? value['results'] ?? value['employees'] ?? value;
      if (value is Map) {
        value = value['results'] ?? value['employees'] ?? value['items'] ?? [];
      }
    }
    if (value is List) {
      return value
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }
}
