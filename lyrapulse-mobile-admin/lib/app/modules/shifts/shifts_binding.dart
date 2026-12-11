import 'package:get/get.dart';
import 'shifts_controller.dart';

class ShiftsBinding extends Bindings {
  @override
  void dependencies() => Get.lazyPut(() => ShiftsController());
}
