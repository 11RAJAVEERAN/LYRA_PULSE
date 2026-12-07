import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../app/theme/app_colors.dart';
import 'package:flutter/material.dart';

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
          'Approved', AppColors.success, Color(0xFFE8F7EE));
    case 'rejected':
    case 'not approved':
    case 'not_approved':
      return const LeaveStatusStyle(
          'Not Approved', AppColors.error, Color(0xFFFDECEC));
    case 'withdrawn': 
    case 'cancelled':
      return const LeaveStatusStyle(
          'Withdrawn', AppColors.textSecondary, Color(0xFFF1F2F4));
    default:
      return const LeaveStatusStyle(
          'Pending', Color(0xFF1585C7), Color(0xFFE6F3FB));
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