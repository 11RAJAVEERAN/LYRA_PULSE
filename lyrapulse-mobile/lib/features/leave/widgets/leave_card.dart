import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/theme/app_colors.dart';
import '../models/leave_model.dart';
import 'leave_status_chip.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _two(int n) => n.toString().padLeft(2, '0');

String _fullDate(DateTime d) =>
    '${_two(d.day)} ${_months[d.month - 1]} ${d.year}';

String _appliedText(DateTime d) {
  final l = d.toLocal();
  return 'Applied on ${_fullDate(l)}, ${_two(l.hour)}:${_two(l.minute)}';
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

class LeaveCard extends StatelessWidget {
  final LeaveModel leave;
  final VoidCallback? onTap;
  final VoidCallback? onWithdraw; // null na Withdraw button varadhu

  const LeaveCard({
    super.key,
    required this.leave,
    this.onTap,
    this.onWithdraw,
  });

  @override
  Widget build(BuildContext context) {
    final style = leaveStatusStyle(leave.status);
    final showWithdraw = onWithdraw != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: AppColors.subtleShadow,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: AppColors.surface,
          child: InkWell(
            onTap: onTap,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 5, color: style.color),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _header(style, showWithdraw),
                          const SizedBox(height: 14),
                          _details(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String get _dateTitle {
    if (_sameDay(leave.startDate, leave.endDate)) {
      return _fullDate(leave.startDate);
    }
    final s = leave.startDate;
    return '${_two(s.day)} ${_months[s.month - 1]} - ${_fullDate(leave.endDate)}';
  }

  String get _daysText {
    final isHalf = leave.duration == 'Half Day';
    return '${leave.totalDays} Day${isHalf ? ' (Half Day)' : ''}';
  }

  Widget _header(LeaveStatusStyle style, bool showWithdraw) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Date box
        Container(
          width: 52,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: style.bg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Text(
                _two(leave.startDate.day),
                style: GoogleFonts.inter(
                  color: style.color,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                _weekdays[leave.startDate.weekday - 1],
                style: GoogleFonts.inter(color: style.color, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        // Date + days + applied on
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _dateTitle,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.leaveTextPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _daysText,
                style: GoogleFonts.inter(
                    fontSize: 14, color: AppColors.leaveTextSecondary),
              ),
              const SizedBox(height: 4),
              Text(
                _appliedText(leave.appliedDate),
                style: GoogleFonts.inter(
                    fontSize: 13, color: AppColors.leaveTextMuted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        // Right side: Withdraw (or) status chip + chevron
        if (showWithdraw)
          OutlinedButton(
            onPressed: onWithdraw,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.leavePending,
              side: const BorderSide(color: AppColors.leavePending, width: 1.5),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text('Withdraw',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                LeaveStatusChip(status: leave.status),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right,
                    color: AppColors.leaveTextTertiary, size: 22),
              ],
            ),
          ),
      ],
    );
  }

  Widget _details() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.leaveSurface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(child: _kv('Leave type', leave.leaveType)),
            const VerticalDivider(width: 24, color: AppColors.leaveDivider),
            Expanded(
              child: _kv(
                'Reason',
                leave.reason.trim().isEmpty ? '-' : leave.reason,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k,
            style: GoogleFonts.inter(
                fontSize: 14, color: AppColors.leaveTextTertiary)),
        const SizedBox(height: 4),
        Text(
          v,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
              fontSize: 15,
              color: AppColors.leaveTextPrimary,
              fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}