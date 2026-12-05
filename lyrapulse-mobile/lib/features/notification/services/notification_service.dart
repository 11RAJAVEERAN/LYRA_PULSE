
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel =
      AndroidNotificationChannel(
    'lyra_pulse_notifications',
    'Lyra Pulse Notifications',
    description: 'Notifications for Lyra Pulse app',
    importance: Importance.high,
    playSound: true,
  );

  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  Future<void> initializeLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const initializationSettings = InitializationSettings(
      android: androidSettings,
    );

   await _localNotifications.initialize(
  settings: initializationSettings,
);

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);
  }

  Future<void> showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;

    if (notification == null) return;

    const androidDetails = AndroidNotificationDetails(
      'lyra_pulse_notifications',
      'Lyra Pulse Notifications',
      channelDescription: 'Notifications for Lyra Pulse app',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
    );

   await _localNotifications.show(
  id: message.hashCode,
  title: notification.title ?? 'Lyra Pulse',
  body: notification.body ?? '',
  notificationDetails: details,
);
  }

  Future<String?> initialize() async {
    await initializeLocalNotifications();

    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    final token = await _messaging.getToken();

    debugPrint('FCM Token: $token');

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('Foreground Notification Received');

      showLocalNotification(message);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('Notification Opened');
      debugPrint('Data: ${message.data}');
    });

    final initialMessage = await _messaging.getInitialMessage();

    if (initialMessage != null) {
      debugPrint('App opened from notification');
      debugPrint('Data: ${initialMessage.data}');
    }

    return token;
  }
}
