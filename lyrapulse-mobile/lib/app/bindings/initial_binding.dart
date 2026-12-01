
import 'dart:async';

import 'package:get/get.dart';

import '../../core/network/dio_client.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../data/providers/api_provider.dart';
import '../../core/services/location_service.dart';
import '../../data/repositories/attendance_repository.dart';
import '../../data/repositories/auth_repository.dart';
import '../../features/attendance/controllers/attendance_controller.dart';
import '../../features/auth/controllers/auth_controller.dart';
import '../../features/profile/controllers/profile_controller.dart';

import '../../features/notification/controllers/notification_controller.dart';
import '../../features/notification/services/notification_service.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<SecureStorageService>(
      SecureStorageService(),
      permanent: true,
    );

    Get.put<DioClient>(
      DioClient(secureStorage: Get.find()),
      permanent: true,
    );

    Get.put<ApiProvider>(
      ApiProvider(Get.find()),
      permanent: true,
    );

    Get.put<AuthRepository>(
      AuthRepository(Get.find(), Get.find()),
      permanent: true,
    );

    Get.put<AuthController>(
      AuthController(),
      permanent: true,
    );

    Get.put<LocationService>(
      LocationService(),
      permanent: true,
    );

    Get.put<AttendanceRepository>(
      AttendanceRepository(Get.find()),
      permanent: true,
    );

    Get.put<AttendanceController>(
      AttendanceController(),
      permanent: true,
    );

    Get.lazyPut<ProfileController>(
      () => ProfileController(),
    );

    // Global notification controller
    if (!Get.isRegistered<NotificationController>()) {
      Get.put<NotificationController>(
        NotificationController(),
        permanent: true,
      );
    }

    // Global notification service
    if (!Get.isRegistered<NotificationService>()) {
      final service = NotificationService();

      Get.put<NotificationController>(
  NotificationController(),
  permanent: true,
);

      unawaited(service.init());
    }
  }
}
