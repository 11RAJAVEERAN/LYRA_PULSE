import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';

import '../../../app/theme/app_colors.dart';
import '../controllers/leave_controller.dart';

class ApplyLeaveScreen extends GetView<LeaveController> {
  const ApplyLeaveScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.textPrimary,
        title: Text(
          'Apply Leave',
          style: GoogleFonts.inter(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ---------------- Leave Type ----------------
              _heading('Leave Type'),
              const SizedBox(height: 13),
              Obx(() {
                final selected = controller.selectedLeaveType.value;
                return DropdownMenu<String>(
                  key: ValueKey('leave_type_$selected'),
                  expandedInsets: EdgeInsets.zero, // full width
                  initialSelection: selected.isEmpty ? null : selected,
                  hintText: 'Leave Type',
                  // leadingIcon: const Icon(
                  //   Icons.category_outlined,
                  //   color: AppColors.textSecondary,
                  // ),
                  requestFocusOnTap: false,
                  enableSearch: false,
                  menuHeight: 300,
                  textStyle: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                  ),
                  inputDecorationTheme: InputDecorationTheme(
                    filled: true,
                    fillColor: AppColors.surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    hintStyle: GoogleFonts.inter(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.primaryBlue,
                        width: 1.5,
                      ),
                    ),
                  ),
                  menuStyle: MenuStyle(
                    backgroundColor:
                        const WidgetStatePropertyAll(AppColors.surface),
                    surfaceTintColor:
                        const WidgetStatePropertyAll(AppColors.transparent),
                    elevation: const WidgetStatePropertyAll(6),
                    shape: WidgetStatePropertyAll(
                      RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                  dropdownMenuEntries: controller.leaveTypes.map((type) {
                    return DropdownMenuEntry<String>(
                      value: type,
                      label: _leaveTypeLabel(type),
                      style: ButtonStyle(
                        textStyle: WidgetStatePropertyAll(
                          GoogleFonts.inter(fontSize: 14),
                        ),
                        foregroundColor: const WidgetStatePropertyAll(
                          AppColors.textPrimary,
                        ),
                      ),
                    );
                  }).toList(),
                  onSelected: controller.selectLeaveType,
                );
              }),

              const SizedBox(height: 28),

              // ---------------- Select Date ----------------
              _heading('Select Date'),
              const SizedBox(height: 13),
              Obx(() {
                final start = controller.startDate.value;
                final end = controller.endDate.value;

                return Row(
                  children: [
                    _dateBox(
                      label: 'Start Date',
                      date: start,
                      onTap: () => _pickDate(context, isStart: true),
                    ),
                    const SizedBox(width: 12),
                    _dateBox(
                      label: 'End Date',
                      date: end,
                      onTap: () => _pickDate(context, isStart: false),
                    ),
                  ],
                );
              }),
              Obx(
                () => controller.approvedLeaves.isEmpty
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          'Dates with approved leave are unavailable.',
                          style: GoogleFonts.inter(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
              ),

              const SizedBox(height: 28),

              // ---------------- Applying Leave For ----------------
              _heading('Applying Leave For'),
              const SizedBox(height: 13),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _durationOption('Full Day'),
                        const SizedBox(width: 12),
                        _durationOption('Half Day'),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total Leave Days',
                          style: GoogleFonts.inter(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Obx(() {
                          final d = controller.calculatedDays;
                          final text = d == d.truncateToDouble()
                              ? d.toInt().toString()
                              : d.toString();
                          return Text(
                            '$text Days',
                            style: GoogleFonts.inter(
                              color: AppColors.primaryBlue,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          );
                        }),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),
              

              // ---------------- Reason ----------------
              _heading('Mention Reason'),
              const SizedBox(height: 12),
              TextField(
                controller: controller.reasonController,
                maxLines: 4,
                style: GoogleFonts.inter(fontSize: 14),
                onChanged: (value) {
                  controller.reason.value = value;
                },
                decoration: _decoration(
                  'Enter your leave reason...',
                  Icons.edit_note,
                ).copyWith(
                  alignLabelWithHint: true,
                ),
              ),

              // ---------------- Balance error ----------------
              Obx(() {
                final exceeds =
                    controller.selectedLeaveType.value.isNotEmpty &&
                        controller.selectedLeaveType.value != 'LWP' &&
                        controller.calculatedDays >
                            controller.selectedLeaveBalance;

                return exceeds
                    ? Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 16,
                              color: AppColors.error,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Insufficient leave balance.',
                              style: GoogleFonts.inter(
                                color: AppColors.error,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink();
              }),
            ],
          ),
        ),
      ),

      // ---------------- Fixed bottom button ----------------
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            child: Obx(
              () => SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed:
                      controller.isFormValid && !controller.isLoading.value
                          ? controller.submitLeave
                          : null,
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: AppColors.surface,
                    disabledBackgroundColor: AppColors.borderStrong,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: controller.isLoading.value
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            color: AppColors.surface,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Text(
                          'Confirm Apply',
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _leaveTypeLabel(String type) {
    return type == 'LWP' ? 'Loss of Pay' : '$type Leave';
  }

  Widget _durationOption(String value) {
    return Expanded(
      child: Obx(() {
        final selected = controller.selectedDuration.value == value;
        final disabled = value == 'Half Day' && !controller.isSingleDay;

        return Opacity(
          opacity: disabled ? 0.4 : 1,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: disabled ? null : () => controller.selectDuration(value),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: selected ? AppColors.infoBackground : AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color:
                      selected ? AppColors.primaryBlue : AppColors.borderStrong,
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: Center(
                child: Text(
                  value,
                  style: GoogleFonts.inter(
                    color: selected
                        ? AppColors.primaryBlue
                        : AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _dateBox({
    required String label,
    required DateTime? date,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.calendar_month,
                color: AppColors.primaryBlue,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      date == null ? 'Select' : _date(date),
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate(BuildContext context, {required bool isStart}) async {
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);

    if (!isStart && controller.startDate.value == null) {
      Get.snackbar(
        'Start Date',
        'First select the start date.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    final first = isStart ? todayOnly : controller.startDate.value!;
    final initial = isStart
        ? (controller.startDate.value ?? todayOnly)
        : (controller.endDate.value ?? first);

    final last = DateTime(today.year + 1, 12, 31);
    var suggested = initial.isBefore(first) ? first : initial;
    while (!suggested.isAfter(last) && controller.isApprovedDate(suggested)) {
      suggested = suggested.add(const Duration(days: 1));
    }
    if (suggested.isAfter(last)) {
      Get.snackbar(
        'No available date',
        'There are no selectable dates in this range.',
      );
      return;
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: suggested,
      firstDate: first,
      lastDate: last,
      selectableDayPredicate: (day) => !controller.isApprovedDate(day),
    );

    if (picked == null) return;

    if (isStart) {
      controller.setStartDate(picked);
    } else {
      controller.setEndDate(picked);
    }
  }

  Widget _heading(String title) {
    return Text(
      title,
      style: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimary,
      ),
    );
  }

  InputDecoration _decoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(
        color: AppColors.textSecondary,
        fontSize: 14,
      ),
      prefixIcon: Icon(icon, color: AppColors.textSecondary),
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.all(16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
      ),
    );
  }

  String _date(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}