
import 'package:get/get.dart';

import '../controllers/notification_controller.dart';
import '../services/notification_service.dart';

class NotificationBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<NotificationController>()) {
      Get.put<NotificationController>(
        NotificationController(),
        permanent: true,
      );
    }

    if (!Get.isRegistered<NotificationService>()) {
      final service = NotificationService();

      Get.put<NotificationService>(
        service,
        permanent: true,
      );

      service.init();
    }
  }
}
