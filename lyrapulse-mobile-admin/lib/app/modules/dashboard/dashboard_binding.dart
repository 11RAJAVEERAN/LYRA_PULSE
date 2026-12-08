import 'package:get/get.dart';
import '../attendance/attendance_controller.dart';
import '../employees/employees_controller.dart';
import 'dashboard_controller.dart';

class DashboardBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => DashboardController());
    Get.lazyPut(() => EmployeesController());
    Get.lazyPut(() => AttendanceController());
  }
}
