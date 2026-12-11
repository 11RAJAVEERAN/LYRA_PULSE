import 'package:get/get.dart';

import '../attendance/attendance_controller.dart';
import '../employees/employees_controller.dart';
import '../home/home_controller.dart';
import '../more/more_controller.dart';
import 'main_controller.dart';

/// Bottom-nav shell + 4 tab controllers.
class MainBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => MainController());
    Get.lazyPut(() => HomeController());
    Get.lazyPut(() => EmployeesController());
    Get.lazyPut(() => AttendanceController());
    Get.lazyPut(() => MoreController());
  }
}
