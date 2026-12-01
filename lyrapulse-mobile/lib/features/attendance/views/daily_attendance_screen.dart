import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/attendance_model.dart';
import '../controllers/daily_attendance_controller.dart';

class DailyAttendanceScreen extends GetView<DailyAttendanceController> {
  const DailyAttendanceScreen({super.key});

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  static const _weekdays = [
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
  ];

  String _dateLabel(DateTime value) =>
      '${_weekdays[value.weekday - 1]}, ${value.day.toString().padLeft(2, '0')} ${_months[value.month - 1]} ${value.year}';

  String _duration(int? seconds) => seconds == null
      ? '—'
      : Formatters.durationShort(Duration(seconds: seconds));

  String _shiftTime(String? value) {
    if (value == null || value.isEmpty) return '—';
    final parts = value.split(':');
    if (parts.length < 2) return value;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return value;
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    return '${displayHour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} ${hour >= 12 ? 'PM' : 'AM'}';
  }

  String _classification(String value) {
    switch (value) {
      case 'FD': return 'Present';
      case 'HD': return 'Half day';
      case 'A': return 'Absent';
      case 'WO': return 'Week off';
      default: return value.isEmpty ? 'Attendance' : value;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceMuted,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: Get.back,
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.primaryDark),
        ),
        title: Text('Attendance History', style: GoogleFonts.inter(
          color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w700,
        )),
      ),
      body: Obx(() {
        if (controller.isLoading.value && controller.detail.value == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (controller.errorMessage.value != null && controller.detail.value == null) {
          return _errorState();
        }
        final detail = controller.detail.value;
        if (detail == null) return _errorState();
        return RefreshIndicator(
          onRefresh: controller.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              _dateCard(detail.attendanceDate, detail.classification),
              const SizedBox(height: 14),
              _summaryCard(detail),
              const SizedBox(height: 22),
              Row(children: [
                const Icon(Icons.show_chart_rounded, color: AppColors.primaryBlue, size: 20),
                const SizedBox(width: 8),
                Text('Your activity', style: GoogleFonts.inter(
                  color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w700,
                )),
              ]),
              const SizedBox(height: 12),
              if (detail.sessions.isEmpty)
                _emptyState()
              else
                _activityCard(detail.sessions),
              if (controller.errorMessage.value != null) ...[
                const SizedBox(height: 12),
                Text(controller.errorMessage.value!, textAlign: TextAlign.center,
                  style: GoogleFonts.inter(color: AppColors.error, fontSize: 12)),
              ],
            ],
          ),
        );
      }),
    );
  }

  Widget _errorState() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.textSecondary),
        const SizedBox(height: 12),
        Text(controller.errorMessage.value ?? 'Attendance details could not be loaded.',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        TextButton.icon(onPressed: controller.load,
          icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
      ]),
    ),
  );

  Widget _dateCard(DateTime date, String status) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    decoration: _cardDecoration(),
    child: Row(children: [
      const Icon(Icons.calendar_today_rounded, color: AppColors.primaryBlue, size: 20),
      const SizedBox(width: 10),
      Expanded(child: Text(_dateLabel(date), style: GoogleFonts.inter(
        color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w600,
      ))),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: AppColors.infoSurface, borderRadius: BorderRadius.circular(12)),
        child: Text(_classification(status), style: GoogleFonts.inter(
          color: AppColors.primaryBlue, fontSize: 10, fontWeight: FontWeight.w600,
        )),
      ),
    ]),
  );

  Widget _summaryCard(DailyAttendanceDetail detail) => Container(
    padding: const EdgeInsets.all(16),
    decoration: _cardDecoration(),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.timer_outlined, size: 16, color: AppColors.primaryBlue),
        const SizedBox(width: 7),
        Text('WORKING HOURS', style: GoogleFonts.inter(
          color: AppColors.textSecondary, fontSize: 11, fontWeight: FontWeight.w700,
          letterSpacing: .35,
        )),
      ]),
      const SizedBox(height: 6),
      Text(_duration(detail.workingSeconds), style: GoogleFonts.inter(
        color: AppColors.primaryDark, fontSize: 29, fontWeight: FontWeight.w700,
      )),
      const Divider(height: 20),
      _summaryRow('Total Break Time', _duration(detail.breakSeconds)),
      const SizedBox(height: 8),
      _summaryRow('Shift Timing', detail.shiftStart == null || detail.shiftEnd == null
        ? 'Not assigned'
        : '${_shiftTime(detail.shiftStart)} – ${_shiftTime(detail.shiftEnd)}'),
      if (detail.shiftName != null && detail.shiftName!.isNotEmpty) ...[
        const SizedBox(height: 5),
        Text(detail.shiftName!, style: GoogleFonts.inter(
          color: AppColors.textSecondary, fontSize: 11,
        )),
      ],
    ]),
  );

  Widget _summaryRow(String label, String value) => Row(children: [
    Expanded(child: Text(label, style: GoogleFonts.inter(
      color: AppColors.textSecondary, fontSize: 12,
    ))),
    Text(value, textAlign: TextAlign.right, style: GoogleFonts.inter(
      color: AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600,
    )),
  ]);

  Widget _activityCard(List<DailyAttendanceSession> sessions) {
    final ordered = [...sessions]..sort((a, b) =>
      (a.checkInAt ?? a.checkOutAt ?? DateTime(1970)).compareTo(
        b.checkInAt ?? b.checkOutAt ?? DateTime(1970)));
    final children = <Widget>[];
    for (var index = 0; index < ordered.length; index++) {
      final session = ordered[index];
      if (index > 0) {
        final previousOut = ordered[index - 1].checkOutAt;
        final nextIn = session.checkInAt;
        if (previousOut != null && nextIn != null && !nextIn.isBefore(previousOut)) {
          children.add(_breakRow(nextIn.difference(previousOut)));
        }
      }
      children.add(_punchRow('Punch In', session.checkInAt, true));
      children.add(const SizedBox(height: 15));
      children.add(_punchRow('Punch Out', session.checkOutAt, false));
      if (index + 1 < ordered.length) children.add(const SizedBox(height: 8));
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 17, 14, 15),
      decoration: _cardDecoration(),
      child: Column(children: children),
    );
  }

  Widget _punchRow(String title, DateTime? time, bool isIn) => Row(children: [
    Container(width: 26, height: 26,
      decoration: BoxDecoration(color: AppColors.infoSurface, borderRadius: BorderRadius.circular(8)),
      child: Icon(isIn ? Icons.login_rounded : Icons.logout_rounded,
        color: isIn ? AppColors.success : AppColors.warning, size: 17)),
    const SizedBox(width: 10),
    Expanded(child: Text(title, style: GoogleFonts.inter(
      color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w500,
    ))),
    Text(Formatters.time12(time, placeholder: 'Missing'), style: GoogleFonts.inter(
      color: AppColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w600,
    )),
  ]);

  Widget _breakRow(Duration duration) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(children: [
      const Expanded(child: Divider(color: AppColors.border)),
      Container(margin: const EdgeInsets.symmetric(horizontal: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.warningBackground)),
        child: Text('${duration.inMinutes} min break', style: GoogleFonts.inter(
          color: AppColors.warning, fontSize: 10, fontWeight: FontWeight.w600,
        ))),
      const Expanded(child: Divider(color: AppColors.border)),
    ]),
  );

  Widget _emptyState() => Container(
    padding: const EdgeInsets.all(28),
    decoration: _cardDecoration(),
    child: Column(children: [
      const Icon(Icons.access_time_rounded, size: 35, color: AppColors.textSecondary),
      const SizedBox(height: 9),
      Text('No attendance records for this day', textAlign: TextAlign.center,
        style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 13)),
    ]),
  );

  BoxDecoration _cardDecoration() => BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: AppColors.border.withValues(alpha: .75)),
    boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: .035),
      blurRadius: 14, offset: const Offset(0, 5))],
  );
}
