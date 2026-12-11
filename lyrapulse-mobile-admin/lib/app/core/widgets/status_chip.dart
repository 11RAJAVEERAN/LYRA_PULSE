import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import '../utils/formatters.dart';

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});

  static Color colorFor(String s) {
    final v = s.toLowerCase();
    if (v.contains('absent') ||
        v.contains('inactive') ||
        v.contains('reject') ||
        v.contains('fail')) {
      return AppColors.danger;
    }
    if (v.contains('late') ||
        v.contains('pending') ||
        v.contains('half') ||
        v.contains('leave')) {
      return AppColors.warning;
    }
    if (v.contains('present') ||
        v.contains('active') ||
        v.contains('approv') ||
        v.contains('success')) {
      return AppColors.success;
    }
    return AppColors.muted;
  }

  @override
  Widget build(BuildContext context) {
    final c = colorFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(labelOf(status),
          style: GoogleFonts.inter(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}
