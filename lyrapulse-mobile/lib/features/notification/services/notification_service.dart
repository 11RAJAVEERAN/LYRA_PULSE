
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/routes/app_routes.dart';
import '../controllers/notification_controller.dart';
import '../models/notification_model.dart';

const AndroidNotificationChannel lyraNotificationChannel =
    AndroidNotificationChannel(
  'lyra_pulse_channel',
  'Lyra Pulse Notifications',
  description: 'Employee app notifications',
  importance: Importance.max,
);

class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  Future<void> init() async {
    if (_isInitialized) return;

    try {
      // 1. Request notification permission.
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      debugPrint(
        'Notification permission: ${settings.authorizationStatus}',
      );

      // 2. Initialize local notifications.
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      const initializationSettings = InitializationSettings(
        android: androidSettings,
      );

      await _localNotifications.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse: (response) {
          _openNotificationScreen();
        },
      );

      // 3. Create Android notification channel.
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(lyraNotificationChannel);

      // 4. Listen for foreground notifications.
      FirebaseMessaging.onMessage.listen(
        (RemoteMessage message) async {
          debugPrint('Foreground notification received');

          await _saveToHistory(message);
          await showLocalNotification(message);
        },
        onError: (error) {
          debugPrint('Foreground notification error: $error');
        },
      );

      // 5. Listen when user taps an FCM notification.
      FirebaseMessaging.onMessageOpenedApp.listen(
        (RemoteMessage message) {
          debugPrint('Notification opened: ${message.data}');
          _openNotificationScreen();
        },
        onError: (error) {
          debugPrint('Notification open error: $error');
        },
      );

      // 6. Listen for FCM token refresh.
      _messaging.onTokenRefresh.listen(
        (newToken) {
          debugPrint('LYRA NEW FCM TOKEN: $newToken');

          // TODO: Send refreshed FCM token to Django backend.
        },
        onError: (error) {
          debugPrint('FCM token refresh error: $error');
        },
      );

      _isInitialized = true;

      // 7. Get current FCM token.
      await _getFcmToken();

      // 8. Check whether app was opened from an FCM notification.
      final initialMessage = await _messaging.getInitialMessage();

      if (initialMessage != null) {
        debugPrint(
          'App opened from notification: ${initialMessage.data}',
        );
        _openNotificationScreen();
      }

      // 9. Check whether app was opened from a local notification.
      final launchDetails =
          await _localNotifications.getNotificationAppLaunchDetails();

      if (launchDetails?.didNotificationLaunchApp ?? false) {
        _openNotificationScreen();
      }

      debugPrint('Lyra Pulse Notification Service Initialized');
    } catch (e, stackTrace) {
      debugPrint('Notification initialization failed: $e');
      debugPrint('$stackTrace');
    }
  }

  // Get actual FCM registration token.
  Future<void> _getFcmToken() async {
    try {
      final token = await _messaging.getToken();

      if (token != null && token.isNotEmpty) {
        debugPrint('LYRA FCM TOKEN: $token');

        // TODO: Send this FCM token to Django backend.
        // Backend field: fcm_token
      } else {
        debugPrint('FCM token is not available');
      }
    } catch (e) {
      debugPrint('FCM token retrieval failed: $e');
    }
  }

  // Save received notification to local history.
  Future<void> _saveToHistory(RemoteMessage message) async {
    if (!Get.isRegistered<NotificationController>()) return;

    final controller = Get.find<NotificationController>();

    final notification = NotificationModel(
      messageId: message.messageId,
      title: message.notification?.title ??
          message.data['title']?.toString() ??
          'Lyra Pulse',
      body: message.notification?.body ??
          message.data['body']?.toString() ??
          '',
      receivedAt: message.sentTime ?? DateTime.now(),
      data: Map<String, dynamic>.from(message.data),
    );

    await controller.addNotification(notification);
  }

  // Display local notification.
  Future<void> showLocalNotification(RemoteMessage message) async {
    final title = message.notification?.title ??
        message.data['title']?.toString() ??
        'Lyra Pulse';

    final body = message.notification?.body ??
        message.data['body']?.toString() ??
        '';

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        lyraNotificationChannel.id,
        lyraNotificationChannel.name,
        channelDescription: lyraNotificationChannel.description,
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
    );

    await _localNotifications.show(
      id: message.messageId?.hashCode ??
          DateTime.now().microsecondsSinceEpoch.remainder(2147483647),
      title: title,
      body: body,
      notificationDetails: details,
      payload: jsonEncode(message.data),
    );
  }

  // Navigate to notification screen.
  void _openNotificationScreen() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.currentRoute != AppRoutes.notification) {
        Get.toNamed(AppRoutes.notification);
      }
    });
  }
}

// Background handler must remain top-level.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  try {
    await Firebase.initializeApp();

    final prefs = await SharedPreferences.getInstance();

    final storedData = prefs.getString(
      NotificationController.storageKey,
    );

    List<dynamic> history = [];

    if (storedData != null) {
      try {
        final decoded = jsonDecode(storedData);

        if (decoded is List) {
          history = decoded;
        }
      } catch (_) {
        history = [];
      }
    }

    final messageId = message.messageId;

    final alreadyExists = messageId != null &&
        history.any(
          (item) =>
              item is Map &&
              item['messageId'] == messageId,
        );

    if (alreadyExists) return;

    final title = message.notification?.title ??
        message.data['title']?.toString() ??
        'Lyra Pulse';

    final body = message.notification?.body ??
        message.data['body']?.toString() ??
        '';

    history.insert(0, {
      'messageId': messageId,
      'title': title,
      'body': body,
      'receivedAt': (message.sentTime ?? DateTime.now())
          .toIso8601String(),
      'data': message.data,
      'isRead': false,
    });

    if (history.length > NotificationController.maxHistory) {
      history = history
          .take(NotificationController.maxHistory)
          .toList();
    }

    await prefs.setString(
      NotificationController.storageKey,
      jsonEncode(history),
    );

    // Android automatically displays notification payloads
    // when the app is in the background.
    // Display a local notification for data-only messages.
    if (message.notification == null) {
      final plugin = FlutterLocalNotificationsPlugin();

      const initializationSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );

      await plugin.initialize(
        settings: initializationSettings,
      );

      await plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(lyraNotificationChannel);

      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          lyraNotificationChannel.id,
          lyraNotificationChannel.name,
          channelDescription: lyraNotificationChannel.description,
          importance: Importance.max,
          priority: Priority.high,
        ),
      );

      await plugin.show(
        id: messageId?.hashCode ??
            DateTime.now().microsecondsSinceEpoch.remainder(2147483647),
        title: title,
        body: body,
        notificationDetails: details,
        payload: jsonEncode(message.data),
      );
    }

    debugPrint('Background notification saved: $messageId');
  } catch (e, stackTrace) {
    debugPrint('Background notification handler failed: $e');
    debugPrint('$stackTrace');
  }
}
