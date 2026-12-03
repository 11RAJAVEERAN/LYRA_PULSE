import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../app/theme/app_colors.dart';
import '../controllers/calendar_controller.dart';

class AttendanceCalendarGrid extends StatelessWidget {
  final CalendarController controller;
  final ValueChanged<DateTime>? onDateTap;

  const AttendanceCalendarGrid({
    super.key,
    required this.controller,
    this.onDateTap,
  });

  // Entha format-la status vandhaalum standard key-a maathum
  String _normalize(String status) {
    final s = status.toLowerCase().replaceAll(RegExp(r'[\s_\-]'), '');
    if (s.contains('absent') || s == 'a') return 'absent';
    if (s.contains('present') || s == 'p') return 'present';
    if (s.contains('halfday')) return 'halfday';
    if (s.contains('onleave') || s == 'leave') return 'leave';
    if (s.contains('weekoff')) return 'weekoff';
    if (s.contains('holiday')) return 'holiday';
    if (s.contains('punch')) return 'puncherror';
    if (s.contains('late')) return 'late';
    return s;
  }

  Color _statusColor(String key) {
    switch (key) {
      case 'present':
        return const Color(0xFFBBF7D0); // green bg
      case 'absent':
        return const Color(0xFFFECACA); // red bg
      case 'leave':
        return AppColors.secondarySoft;
      case 'halfday':
      case 'late':
      case 'puncherror':
        return AppColors.warningBackground;
      case 'holiday':
        return AppColors.infoSurface;
      case 'weekoff':
      default:
        return AppColors.surfaceMuted;
    }
  }

  Color _textColor(String key) {
    switch (key) {
      case 'present':
        return const Color(0xFF16A34A); // green text
      case 'absent':
        return const Color(0xFFDC2626); // red text
      case 'leave':
        return AppColors.secondaryDark;
      case 'halfday':
      case 'late':
      case 'puncherror':
        return AppColors.warningDark;
      case 'holiday':
        return AppColors.accent;
      default:
        return AppColors.textSecondary;
    }
  }

  Color _borderColor(String key) {
    switch (key) {
      case 'present':
        return AppColors.success.withValues(alpha: 0.3);
      case 'absent':
        return AppColors.error.withValues(alpha: 0.3);
      default:
        return AppColors.border;
    }
  }

  @override
  Widget build(BuildContext context) {
    final offset = controller.firstWeekdayOffset;
    final totalDays = controller.daysInMonth;
    final cellCount = ((offset + totalDays + 6) ~/ 7) * 7;
    final today = DateTime.now();

    return Column(
      children: [
        Row(
          children:
              ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'].map((day) {
            return Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    day,
                    style: GoogleFonts.inter(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cellCount,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 7,
            crossAxisSpacing: 7,
            childAspectRatio: 0.99,
          ),
          itemBuilder: (context, index) {
            final day = index - offset + 1;

            if (day < 1 || day > totalDays) {
              return const SizedBox.shrink();
            }

            final month = controller.currentMonth.value;
            final date = DateTime(month.year, month.month, day);
            final selected = date.year == controller.selectedDate.value.year &&
                date.month == controller.selectedDate.value.month &&
                date.day == controller.selectedDate.value.day;
            final isToday = date.year == today.year &&
                date.month == today.month &&
                date.day == today.day;

            final rawStatus = controller.statusForDay(day);
            final key = _normalize(rawStatus);

            // Debug: status enna varudhu nu console-la paaru (later remove pannu)

            final baseColor = _statusColor(key);
            final baseTextColor = _textColor(key);

            // Present / Absent-na selected-a irundhaalum status color-a irukkum
            final keepStatusBg = key == 'present' || key == 'absent';
            final useSelectedStyle = selected && !keepStatusBg;

            return InkWell(
              onTap: () {
                controller.selectDate(day);
                onDateTap?.call(date);
              },
              borderRadius: BorderRadius.circular(100),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                decoration: BoxDecoration(
                  color: useSelectedStyle ? AppColors.infoSurface : baseColor,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(
                    color: (selected || isToday)
                        ? AppColors.primaryBlue
                        : _borderColor(key),
                    width: (selected || isToday) ? 2.8 : 2,
                  ),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Text(
                        '$day',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: (selected || isToday)
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: useSelectedStyle
                              ? AppColors.primaryBlue
                              : baseTextColor,
                        ),
                      ),
                    ),
                    if (key == 'late' || key == 'puncherror')
                      Positioned(
                        bottom: 3,
                        left: 0,
                        right: 0,
                        child: Icon(
                          key == 'late'
                              ? Icons.access_time_rounded
                              : Icons.warning_amber_rounded,
                          size: 11,
                          color: AppColors.warning,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}