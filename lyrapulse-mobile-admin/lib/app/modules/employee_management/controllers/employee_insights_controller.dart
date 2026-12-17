import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/attendance_day_model.dart';
import '../models/employee_model.dart';
import '../services/employee_management_api.dart';

class EmployeeInsightsController extends GetxController {
  EmployeeInsightsController(this._api);

  final EmployeeManagementApi _api;
  final isLoading = false.obs;
  final errorMessage = ''.obs;
  final attendanceDays = <AttendanceDayModel>[].obs;
  final selectedMonth = DateTime(DateTime.now().year, DateTime.now().month).obs;
  final employee = Rxn<EmployeeModel>();
  final employeeDetails = <String, dynamic>{}.obs;

  @override
  void onInit() {
    super.onInit();
    final arg = Get.arguments;
    if (arg is EmployeeModel) employee.value = arg;
    if (employee.value != null) loadInsights();
  }

  Future<void> loadInsights() async {
    final current = employee.value;
    if (current == null) return;
    try {
      isLoading.value = true;
      errorMessage.value = '';
      final results = await Future.wait([
        _api.getEmployee(current.id),
        _api.getAttendance(current.id),
      ]);
      employeeDetails.assignAll(_unwrapMap(results[0]));
      attendanceDays.assignAll(_extractAttendance(results[1]));
    } catch (e) {
      errorMessage.value = 'Unable to load insights. Please try again.';
    } finally {
      isLoading.value = false;
    }
  }

  void previousMonth() {
    final d = selectedMonth.value;
    selectedMonth.value = DateTime(d.year, d.month - 1);
  }

  void nextMonth() {
    final d = selectedMonth.value;
    selectedMonth.value = DateTime(d.year, d.month + 1);
  }

  AttendanceDayModel? dayFor(DateTime date) {
    for (final item in attendanceDays) {
      if (item.date.year == date.year &&
          item.date.month == date.month &&
          item.date.day == date.day) return item;
    }
    return null;
  }

  Future<void> openMoreDetail(String key) async {
    final id = employee.value?.id;
    if (id == null) return;
    try {
      if (key == 'shift') {
        await _api.getShiftHistory(id);
        Get.snackbar('Manage Shift', 'Shift history loaded.');
      } else if (key == 'documents') {
        await _api.getDocuments(id);
        Get.snackbar('Document Library', 'Employee documents loaded.');
      } else if (key == 'basic') {
        Get.dialog(GetAlertDialog(details: employeeDetails));
      } else {
        Get.snackbar(key, 'இந்த feature-க்கு API route வழங்கப்படவில்லை.');
      }
    } catch (_) {
      Get.snackbar(key, 'Unable to load this information.');
    }
  }

  static Map<String, dynamic> _unwrapMap(dynamic raw) {
    if (raw is Map) {
      final value = raw['data'] ?? raw;
      if (value is Map) return Map<String, dynamic>.from(value);
    }
    return {};
  }

  static List<AttendanceDayModel> _extractAttendance(dynamic raw) {
    dynamic value = raw;
    if (value is Map) {
      value = value['data'] ?? value;
      if (value is Map) {
        value = value['results'] ??
            value['attendance'] ??
            value['records'] ??
            value['days'] ??
            [];
      }
    }
    if (value is List) {
      return value
          .whereType<Map>()
          .map((e) => AttendanceDayModel.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.date.year > 2000)
          .toList();
    }
    return [];
  }
}

class GetAlertDialog extends StatelessWidget {
  const GetAlertDialog({super.key, required this.details});

  final Map<String, dynamic> details;

  @override
  Widget build(BuildContext context) {
    final entries = details.entries
        .where((e) => e.value != null && e.value.toString().trim().isNotEmpty)
        .take(12)
        .toList();
    return AlertDialog(
      title: const Text('Basic Details'),
      content: SizedBox(
        width: double.maxFinite,
        child: entries.isEmpty
            ? const Text('Employee details are not available in the response.')
            : ListView(
                shrinkWrap: true,
                children: entries.map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text('${e.key.replaceAll('_', ' ')}: ${e.value}'),
                )).toList(),
              ),
      ),
      actions: [
        TextButton(onPressed: () => Get.back(), child: const Text('Close')),
      ],
    );
  }
}
