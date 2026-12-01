
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/notification_controller.dart';
import '../widgets/notification_card.dart';

class NotificationScreen extends GetView<NotificationController> {
  const NotificationScreen({super.key});

  static const Color primary = Color(0xFF172554);
  static const Color blue = Color(0xFF2563EB);
  static const Color background = Color(0xFFF5F7FB);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Notifications',
          style: TextStyle(
            color: primary,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),



actions: [
  PopupMenuButton<String>(
    icon: const Icon(
      Icons.more_vert,
      color: primary,
    ),
    onSelected: (value) {
      if (value == 'read') {
        controller.markAllAsRead();
      } else if (value == 'clear') {
        _showClearConfirmation(context);
      }
    },
    itemBuilder: (context) => [
      const PopupMenuItem(
        value: 'read',
        child: Row(
          children: [
            Icon(Icons.done_all, size: 20),
            SizedBox(width: 10),
            Text('Read all'),
          ],
        ),
      ),
      const PopupMenuItem(
        value: 'clear',
        child: Row(
          children: [
            Icon(
              Icons.delete_outline,
              color: Colors.redAccent,
              size: 20,
            ),
            SizedBox(width: 10),
            Text('Clear all'),
          ],
        ),
      ),
    ],
  ),
],




      ),
      body: Obx(() {
        if (controller.isLoading.value) {
  return const Center(
    child: CircularProgressIndicator(
      color: blue,
    ),
  );
}
        final allNotifications = controller.notifications;
        final filteredNotifications = controller.filteredNotifications;
        final unreadCount =
            allNotifications.where((item) => !item.isRead).length;

        if (allNotifications.isEmpty) {
          return _emptyState();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF172554),
                    Color(0xFF2563EB),
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.notifications_active_outlined,
                    color: Colors.white,
                    size: 32,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Stay Updated!',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '$unreadCount unread notifications',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // All / Unread filter
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _filterButton(
                    label: 'All',
                    isSelected: !controller.showUnreadOnly.value,
                    onTap: controller.showAllNotifications,
                  ),
                  const SizedBox(width: 10),
                  _filterButton(
                    label: 'Unread ($unreadCount)',
                    isSelected: controller.showUnreadOnly.value,
                    onTap: controller.showUnreadNotifications,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Recent Notifications',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                  Text(
                    '${filteredNotifications.length} shown',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            Expanded(
              child: filteredNotifications.isEmpty
                  ? _emptyUnreadState()
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 20),
                      itemCount: filteredNotifications.length,
                      itemBuilder: (context, index) {
                        final notification = filteredNotifications[index];

                        // Find the original index before performing actions.
                        final originalIndex =
                            controller.notifications.indexOf(notification);

                        return NotificationCard(
                          notification: notification,
                          onTap: () {
                            if (originalIndex != -1) {
                              controller.markAsRead(originalIndex);
                            }
                          },
                          onDelete: () {
                            if (originalIndex != -1) {
                              controller.deleteNotification(originalIndex);
                            }
                          },
                        );
                      },
                    ),
            ),
          ],
        );
      }),
    );
  }

  Widget _filterButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: isSelected ? blue : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? blue : const Color(0xFFE2E8F0),
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : primary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
  void _showClearConfirmation(BuildContext context) {
  Get.dialog(
    AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      title: const Text('Clear All Notifications?'),
      content: const Text(
        'Are you sure you want to delete all notifications? '
        'This action cannot be undone.',
      ),
      actions: [
        TextButton(
          onPressed: Get.back,
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            foregroundColor: Colors.white,
          ),
          onPressed: () async {
            await controller.clearAll();
            Get.back();
          },
          child: const Text('Clear All'),
        ),
      ],
    ),
  );
}

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 100,
            width: 100,
            decoration: BoxDecoration(
              color: const Color(0xFFE8EEFA),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              size: 52,
              color: blue,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'No Notifications Yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'You are all caught up!',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyUnreadState() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.done_all_rounded,
            size: 48,
            color: blue,
          ),
          SizedBox(height: 12),
          Text(
            'No Unread Notifications',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: primary,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'You have read all your notifications.',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}
