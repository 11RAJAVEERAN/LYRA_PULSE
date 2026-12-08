import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../app/theme/app_colors.dart';
import 'package:get/get.dart';

import '../models/leave_model.dart';
import '../services/leave_service.dart';

class LeaveController extends GetxController {
  final LeaveService _service = Get.find<LeaveService>();
  final RxList<LeaveModel> leaveList = <LeaveModel>[].obs;

  final RxMap<String, double> leaveBalances = <String, double>{}.obs;

  final RxInt selectedTab = 0.obs;

  final RxString selectedLeaveType = ''.obs;
  final RxString selectedDuration = 'Full Day'.obs;

  final Rxn<DateTime> startDate = Rxn<DateTime>();
  final Rxn<DateTime> endDate = Rxn<DateTime>();

  final Rx<DateTime> calendarMonth = DateTime.now().obs;

  final TextEditingController reasonController = TextEditingController();

  final RxString reason = ''.obs;

  final RxBool isLoading = false.obs;

  // Balance-la irukkura types + kadaisila LWP (Loss of Pay)
  List<String> get leaveTypes {
    final types = leaveBalances.keys.where((k) => k != 'LWP').toList();
    types.add('LWP');
    return types;
  }

  List<LeaveModel> get pendingLeaves =>
      leaveList.where((e) => e.status == 'Pending').toList();

  List<LeaveModel> get historyLeaves =>
      leaveList.where((e) => e.status != 'Pending').toList();

  List<LeaveModel> get approvedLeaves =>
      leaveList.where((leave) => leave.status == 'Approved').toList();

  DateTime _day(DateTime x) => DateTime(x.year, x.month, x.day);

  /// Antha date range-la already Pending / Approved leave irukka?
  /// Rejected (Not Approved) & Withdrawn leaves block pannaadhu.
  bool hasLeaveConflict(DateTime start, DateTime end) {
    final s = _day(start);
    final e = _day(end);

    return leaveList.any((l) {
      final st = l.status.toLowerCase();
      if (st != 'pending' && st != 'approved') return false;

      final ls = _day(l.startDate);
      final le = _day(l.endDate);

      // date ranges overlap aagudha
      return !s.isAfter(le) && !e.isBefore(ls);
    });
  }

  /// Oru date block-aa (Pending / Approved leave irukka)
  bool isBlockedDate(DateTime date) => hasLeaveConflict(date, date);

  // Calendar sheet ithe names-a use panradhaala, rendume ippo
  // Pending + Approved rendaiyum block pannum.
  bool isApprovedDate(DateTime date) => isBlockedDate(date);

  bool hasApprovedOverlap(DateTime start, DateTime end) =>
      hasLeaveConflict(start, end);

  double get totalAvailableLeaves {
    return leaveBalances.entries
        .where((e) => e.key != 'LWP')
        .fold(0.0, (sum, e) => sum + e.value);
  }

  double get selectedLeaveBalance {
    return leaveBalances[selectedLeaveType.value] ?? 0;
  }

  bool get hasSelectedLeaveBalance =>
      leaveBalances.containsKey(selectedLeaveType.value);

  double get calculatedDays {
    final start = startDate.value;
    if (start == null) return 0;

    // Half Day-na eppavum 0.5
    if (selectedDuration.value == 'Half Day') return 0.5;

    final end = endDate.value ?? start;

    // time part remove panna
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);

    return (e.difference(s).inDays + 1).toDouble();
  }

  // Half Day allow aaga: date select pannala / oru naal mattum select pannirukku
  bool get isSingleDay {
    final start = startDate.value;
    final end = endDate.value;
    if (start == null || end == null) return true;
    return DateUtils.isSameDay(start, end);
  }

  bool get isFormValid {
    if (selectedLeaveType.value.isEmpty ||
        startDate.value == null ||
        endDate.value == null ||
        reason.value.trim().isEmpty) {
      return false;
    }

    if (endDate.value!.isBefore(startDate.value!)) {
      return false;
    }

    // Pending / Approved leave already irundha apply panna koodadhu
    if (hasLeaveConflict(startDate.value!, endDate.value!)) {
      return false;
    }

    if (selectedLeaveType.value != 'LWP' &&
        calculatedDays > selectedLeaveBalance) {
      return false;
    }
    if (selectedDuration.value == 'Half Day' &&
        !DateUtils.isSameDay(startDate.value, endDate.value)) {
      return false;
    }

    return true;
  }

  @override
  void onInit() {
    super.onInit();
    loadLeaves();
  }

  Future<void> loadLeaves() async {
    isLoading.value = true;
    try {
      leaveList.assignAll(await _service.getLeaves());
    } catch (_) {
      Get.snackbar('Unable to load leaves', 'Please try again.');
    } finally {
      isLoading.value = false;
    }
  }

  void changeTab(int index) {
    selectedTab.value = index;
    loadLeaves();
  }

  void selectLeaveType(String? value) {
    if (value == null) return;
    selectedLeaveType.value = value;
  }

  void selectDuration(String value) {
    if (value == 'Half Day' && !isSingleDay) return; // multiple days-ku half day block
    selectedDuration.value = value;
  }

  void selectDate(DateTime date) {
    final selected = DateTime(date.year, date.month, date.day);

    if (startDate.value == null ||
        endDate.value != null ||
        selected.isBefore(startDate.value!)) {
      startDate.value = selected;
      endDate.value = null;
    } else {
      endDate.value = selected;
    }

    // one day-ku mela pona Half Day-a Full Day-ku maathu
    if (!isSingleDay) {
      selectedDuration.value = 'Full Day';
    }
  }

  void _syncDuration() {
    // one day-ku mela pona Half Day-a Full Day-ku maathu
    if (!isSingleDay) {
      selectedDuration.value = 'Full Day';
    }
  }

  void _showDateUnavailable(String message) {
    Get.snackbar(
      'Date unavailable',
      message,
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  void setStartDate(DateTime date) {
    final d = _day(date);

    if (isBlockedDate(d)) {
      _showDateUnavailable(
          'You already have a pending or approved leave on this date.');
      return;
    }
    startDate.value = d;

    // End date illana, illa start-ku munnadi irundha, end = start (one day leave)
    // Ippo irukkura end date vara range-la blocked date irundhaalum end = start
    final currentEnd = endDate.value;
    if (currentEnd == null ||
        currentEnd.isBefore(d) ||
        hasLeaveConflict(d, currentEnd)) {
      endDate.value = d;
    }
    _syncDuration();
  }

  void setEndDate(DateTime date) {
    final end = _day(date);
    final start = startDate.value;
    if (start == null) return;
    if (hasLeaveConflict(start, end)) {
      _showDateUnavailable(
          'The selected range includes a date with pending or approved leave.');
      return;
    }
    endDate.value = end;
    _syncDuration();
  }

  void changeMonth(int offset) {
    final current = calendarMonth.value;

    calendarMonth.value = DateTime(
      current.year,
      current.month + offset,
    );
  }

  void resetDateSelection() {
    startDate.value = null;
    endDate.value = null;
  }

  void clearForm() {
    selectedLeaveType.value = '';
    selectedDuration.value = 'Full Day';
    startDate.value = null;
    endDate.value = null;
    reason.value = '';
    reasonController.clear();
    calendarMonth.value = DateTime.now();
  }

  Future<void> submitLeave() async {
    // Latest leave data eduthu conflict check (vera device-la apply pannirundhaalum pidikkum)
    if (startDate.value != null && endDate.value != null) {
      await loadLeaves();
      if (hasLeaveConflict(startDate.value!, endDate.value!)) {
        Get.snackbar(
          'Already Applied',
          'You already have a pending or approved leave on these dates. '
              'You can apply again only if HR marks it as Not Approved or you withdraw it.',
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }
    }

    if (!isFormValid) {
      Get.snackbar(
        'Invalid Details',
        'Please complete all required fields.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    isLoading.value = true;

    try {
      await _service.applyLeave(
        leaveType: selectedLeaveType.value,
        startDate: startDate.value!,
        endDate: endDate.value!,
        duration: selectedDuration.value,
        reason: reason.value.trim(),
      );
      await loadLeaves();
      clearForm();
      Get.back();
      await Future<void>.delayed(const Duration(milliseconds: 250));

      await Get.dialog<void>(
        Dialog(
          backgroundColor: AppColors.surface,
          surfaceTintColor: AppColors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          child: const Padding(
            padding: EdgeInsets.fromLTRB(24, 30, 24, 22),
            child: LeaveSuccessContent(),
          ),
        ),
        barrierDismissible: false,
      );
    } catch (e) {
      Get.snackbar('Unable to apply leave', _apiErrorMessage(e));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> withdrawLeave(String id) async {
    try {
      await _service.withdrawLeave(id);
      await loadLeaves();
      Get.back();

      Get.snackbar(
        'Success',
        'Leave withdrawn successfully.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (error) {
      Get.snackbar(
        'Unable to withdraw leave',
        _apiErrorMessage(error),
      );
    }
  }

  String _apiErrorMessage(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map) {
        final message = data['message'] ?? data['detail'];
        if (message != null && message.toString().isNotEmpty) {
          return message.toString();
        }
        for (final entry in data.entries) {
          final value = entry.value;
          if (value is List && value.isNotEmpty) return value.first.toString();
          if (value is String && value.isNotEmpty) return value;
        }
      }
    }
    return 'Please check your connection and try again.';
  }

  @override
  void onClose() {
    reasonController.dispose();
    super.onClose();
  }
}

class LeaveSuccessContent extends StatelessWidget {
  const LeaveSuccessContent({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Animated double-ring check icon
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.5, end: 1),
          duration: const Duration(milliseconds: 600),
          curve: Curves.elasticOut,
          builder: (context, scale, child) {
            return Transform.scale(scale: scale, child: child);
          },
          child: Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.successBackground,
            ),
            alignment: Alignment.center,
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.success,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.success.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(
                Icons.check_rounded,
                color: AppColors.surface,
                size: 44,
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),

        Text(
          'Leave Applied!',
          style: GoogleFonts.inter(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Your leave request has been submitted successfully.',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 13,
            height: 1.45,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),

        // Status chip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.warningBackground,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.pending_actions_rounded,
                size: 15,
                color: AppColors.warningDark,
              ),
              const SizedBox(width: 6),
              Text(
                'Pending approval',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.warningDark,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),

        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: () => Get.back(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: AppColors.surface,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              'Done',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}