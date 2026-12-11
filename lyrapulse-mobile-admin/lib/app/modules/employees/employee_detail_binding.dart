import 'package:get/get.dart';
import 'employee_detail_controller.dart';

class EmployeeDetailBinding extends Bindings {
  @override
  void dependencies() => Get.lazyPut(() => EmployeeDetailController());
}
