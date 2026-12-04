
import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/notification_model.dart';
import '../services/notification_service.dart';

class NotificationController extends GetxController {
  final NotificationService _notificationService =
      Get.find<NotificationService>();

  static const String _storageKey = 'lyra_notifications';

  final RxString fcmToken = ''.obs;
  final RxBool isInitialized = false.obs;

  final RxList<NotificationModel> notifications =
      <NotificationModel>[].obs;

  final RxInt unreadCount = 0.obs;

  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _messageSubscription;

  @override
  void onInit() {
    super.onInit();

    _tokenSubscription =
        _notificationService.onTokenRefresh.listen((token) {
      fcmToken.value = token;
    });

    _messageSubscription =
        FirebaseMessaging.onMessage.listen((message) async {
      addNotification(message);

      await _notificationService.showLocalNotification(message);
    });

    initializeNotifications();
  }

  Future<void> initializeNotifications() async {
    try {
      await loadNotifications();

      final token = await _notificationService.initialize();

      fcmToken.value = token ?? '';
      isInitialized.value = true;

      Get.log('Notification Service Initialized');
    } catch (e) {
      Get.log('Notification initialization error: $e');
    }
  }

  Future<void> loadNotifications() async {
    final prefs = await SharedPreferences.getInstance();

    final savedData = prefs.getString(_storageKey);

    if (savedData == null) return;

    try {
      final List<dynamic> decoded = jsonDecode(savedData);

      notifications.assignAll(
        decoded.map(
          (item) => NotificationModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        ),
      );

      updateUnreadCount();
    } catch (e) {
      Get.log('Notification history loading error: $e');
    }
  }

  Future<void> saveNotifications() async {
    final prefs = await SharedPreferences.getInstance();

    final encodedData = jsonEncode(
      notifications.map((item) => item.toJson()).toList(),
    );

    await prefs.setString(_storageKey, encodedData);
  }

  void addNotification(RemoteMessage message) {
    final notification = message.notification;

    if (notification == null) return;

    final id = message.messageId ??
        DateTime.now().microsecondsSinceEpoch.toString();

    // Avoid duplicate messages.
    if (notifications.any((item) => item.id == id)) return;

    final model = NotificationModel(
      id: id,
      title: notification.title ?? 'Lyra Pulse',
      body: notification.body ?? '',
      type: message.data['notification_type']?.toString() ??
          'general',
      referenceId: message.data['reference_id']?.toString(),
      receivedAt: DateTime.now(),
    );

    notifications.insert(0, model);

    updateUnreadCount();
    saveNotifications();
  }

  void updateUnreadCount() {
    unreadCount.value =
        notifications.where((item) => !item.isRead).length;
  }

  void markAsRead(String id) {
    final index = notifications.indexWhere(
      (item) => item.id == id,
    );

    if (index == -1) return;

    notifications[index] =
        notifications[index].copyWith(isRead: true);

    updateUnreadCount();
    saveNotifications();
  }

  void markAllAsRead() {
    for (var i = 0; i < notifications.length; i++) {
      notifications[i] =
          notifications[i].copyWith(isRead: true);
    }

    updateUnreadCount();
    saveNotifications();
  }

  @override
  void onClose() {
    _tokenSubscription?.cancel();
    _messageSubscription?.cancel();

    super.onClose();
  }
}
