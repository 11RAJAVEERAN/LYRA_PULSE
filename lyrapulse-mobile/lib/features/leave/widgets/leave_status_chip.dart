import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';

class LeaveStatusStyle {
  final String label;
  final Color color;
  final Color bg;
  const LeaveStatusStyle(this.label, this.color, this.bg);
}

LeaveStatusStyle leaveStatusStyle(String status) {
  switch (status.toLowerCase().trim()) {
    case 'approved':
      return const LeaveStatusStyle(
          'Approved', AppColors.success, AppColors.leaveApprovedBackground);
    case 'rejected':
    case 'not approved':
    case 'not_approved':
      return const LeaveStatusStyle(
          'Not Approved', AppColors.error, AppColors.leaveRejectedBackground);
    case 'withdrawn': 
    case 'cancelled':
      return const LeaveStatusStyle(
          'Withdrawn', AppColors.textSecondary, AppColors.leaveWithdrawnBackground);
    default:
      return const LeaveStatusStyle(
          'Pending', AppColors.leavePending, AppColors.leavePendingBackground);
  }
}

class LeaveStatusChip extends StatelessWidget {
  final String status;
  const LeaveStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final s = leaveStatusStyle(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: s.bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        s.label,
        style: TextStyle(
          color: s.color,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}