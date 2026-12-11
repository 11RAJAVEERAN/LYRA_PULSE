import 'package:get/get.dart';
import 'designations_controller.dart';

class DesignationsBinding extends Bindings {
  @override
  void dependencies() => Get.lazyPut(() => DesignationsController());
}
