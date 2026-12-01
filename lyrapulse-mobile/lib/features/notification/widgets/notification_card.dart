
import 'package:flutter/material.dart';
import '../models/notification_model.dart';

class NotificationCard extends StatelessWidget {

  final NotificationModel notification;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  const NotificationCard({
    super.key,
    required this.notification,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isRead = notification.isRead;

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: isRead ? Colors.white : const Color(0xFFF0F5FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isRead
              ? const Color(0xFFE8ECF4)
              : const Color(0xFFD5E3FF),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 46,
                width: 46,
                decoration: BoxDecoration(
                  color: isRead
                      ? const Color(0xFFF1F5F9)
                      : const Color(0xFFE0EAFF),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.notifications_active_outlined,
                  color: isRead
                      ? const Color(0xFF64748B)
                      : const Color(0xFF2563EB),
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
             Expanded(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        notification.title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: isRead
              ? FontWeight.w600
              : FontWeight.w700,
          color: const Color(0xFF0F172A),
        ),
      ),
      const SizedBox(height: 5),
      Text(
        notification.body,
        style: const TextStyle(
          fontSize: 13,
          height: 1.4,
          color: Color(0xFF64748B),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        _formatTime(notification.receivedAt),
        style: const TextStyle(
          fontSize: 11,
          color: Color(0xFF94A3B8),
        ),
      ),
    ],
  ),
),

IconButton(
  onPressed: onDelete,
  icon: const Icon(
    Icons.delete_outline,
    color: Colors.redAccent,
    size: 20,
  ),
),
              if (!isRead)
                Container(
                  height: 9,
                  width: 9,
                  margin: const EdgeInsets.only(top: 5, left: 8),
                  decoration: const BoxDecoration(
                    color: Color(0xFF2563EB),
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
          
        ),
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) return 'Just now';
    if (difference.inMinutes < 60) {
      return '${difference.inMinutes} min ago';
    }
    if (difference.inHours < 24) {
      return '${difference.inHours} hours ago';
    }
    if (difference.inDays == 1) return 'Yesterday';

    return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
  }
}
