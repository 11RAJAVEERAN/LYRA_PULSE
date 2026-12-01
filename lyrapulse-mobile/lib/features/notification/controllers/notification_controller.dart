
import 'dart:convert';

import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/notification_model.dart';

class NotificationController extends GetxController {
  static const String storageKey = 'lyra_notification_history';
  static const int maxHistory = 100;

  final notifications = <NotificationModel>[].obs;
  final isLoading = true.obs;
  final showUnreadOnly = false.obs;

  int get unreadCount =>
      notifications.where((item) => !item.isRead).length;

  List<NotificationModel> get filteredNotifications {
    if (showUnreadOnly.value) {
      return notifications.where((item) => !item.isRead).toList();
    }

    return notifications.toList();
  }

  @override
  void onInit() {
    super.onInit();
    loadNotifications();
  }

  void showAllNotifications() {
    showUnreadOnly.value = false;
  }

  void showUnreadNotifications() {
    showUnreadOnly.value = true;
  }

  void toggleUnreadFilter(bool value) {
    showUnreadOnly.value = value;
  }

  Future<void> loadNotifications() async {
    try {
      isLoading.value = true;

      final prefs = await SharedPreferences.getInstance();
      final storedData = prefs.getString(storageKey);

      if (storedData == null) {
        notifications.clear();
        return;
      }

      final decoded = jsonDecode(storedData);

      if (decoded is! List) {
        notifications.clear();
        return;
      }

      final loaded = decoded
          .whereType<Map>()
          .map(
            (item) => NotificationModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();

      notifications.assignAll(
        loaded.take(maxHistory),
      );
    } catch (e) {
      Get.log('Notification history loading failed: $e');
      notifications.clear();
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _saveNotifications() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final encoded = jsonEncode(
        notifications.map((item) => item.toJson()).toList(),
      );

      await prefs.setString(storageKey, encoded);
    } catch (e) {
      Get.log('Notification history saving failed: $e');
    }
  }

  Future<void> addNotification(
    NotificationModel notification,
  ) async {
    final id = notification.messageId;

    if (id != null && id.isNotEmpty) {
      final alreadyExists = notifications.any(
        (item) => item.messageId == id,
      );

      if (alreadyExists) return;
    }

    notifications.insert(0, notification);

    if (notifications.length > maxHistory) {
      notifications.removeRange(
        maxHistory,
        notifications.length,
      );
    }

    await _saveNotifications();
  }

  Future<void> markAsRead(int index) async {
    if (index < 0 || index >= notifications.length) return;

    notifications[index].isRead = true;
    notifications.refresh();

    await _saveNotifications();
  }

  Future<void> markAllAsRead() async {
    for (final item in notifications) {
      item.isRead = true;
    }

    notifications.refresh();
    await _saveNotifications();
  }

  Future<void> deleteNotification(int index) async {
    if (index < 0 || index >= notifications.length) return;

    notifications.removeAt(index);
    await _saveNotifications();
  }

  Future<void> clearAll() async {
    notifications.clear();
    await _saveNotifications();
  }
}
