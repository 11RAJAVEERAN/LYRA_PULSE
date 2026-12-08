import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/routes/app_routes.dart';
import '../controllers/leave_controller.dart';
import '../widgets/leave_card.dart';
import '../widgets/leave_empty_state.dart';
import '../widgets/withdraw_bottom_sheet.dart';

class LeaveScreen extends GetView<LeaveController> {
  const LeaveScreen({super.key});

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
          'Leave',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Column(
        children: [
          _buildTabs(),
          Expanded(
            child: Obx(() {
              final isPending = controller.selectedTab.value == 0;
final leaves = isPending
    ? controller.pendingLeaves.toList()
    : controller.historyLeaves
        .where((l) => l.status.toLowerCase() != 'withdrawn')
        .toList();

              if (leaves.isEmpty) {
                return LeaveEmptyState(
                  title: isPending ? 'No Pending Leaves' : 'No Leave History',
                  subtitle: isPending
                      ? 'You currently have no pending leave applications.'
                      : 'Your approved, rejected and withdrawn leaves will appear here.',
                );
              }

              return Column(
                children: [
                  _buildHeader(leaves.length, isPending),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () async {
                        await controller.loadLeaves();
                      },
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
                        itemCount: leaves.length,
                       itemBuilder: (context, index) {
  final leave = leaves[index];

  return LeaveCard(
    leave: leave,
    // Pending tab la mattum Withdraw. History la status chip varum.
    onWithdraw: isPending
        ? () {
            Get.bottomSheet(
              WithdrawBottomSheet(leave: leave),
              isScrollControlled: true,
              backgroundColor: AppColors.surface,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
            );
          }
        : null,
  );
},

                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: AppColors.surface,
        elevation: 5,
        onPressed: () async {
          await controller.loadLeaves();
          controller.clearForm();
          Get.toNamed(AppRoutes.applyLeave);
        },
        child: const Icon(Icons.add, size: 30),
      ),
    );
  }

  // "3 Leave" + Filters (History tab la mattum Filters kaattum)
  Widget _buildHeader(int count, bool isPending) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$count Leave',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          if (!isPending)
            TextButton.icon(
              onPressed: () {
                // TODO: ungal existing filter / leave_calendar_sheet open pannunga
              },
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryBlue,
                backgroundColor: AppColors.primaryBlue.withOpacity(0.1),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.tune, size: 20),
              label: Text(
                'Filters',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTabs() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: AppColors.leaveTabs,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Obx(
          () => Row(
            children: [
              _tab('Pending', 0, Icons.assignment_outlined),
              _tab('History', 1, Icons.history),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tab(String title, int index, IconData icon) {
    final selected = controller.selectedTab.value == index;
    final color = selected ? AppColors.primaryBlue : AppColors.textSecondary;

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => controller.changeTab(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.surface : AppColors.transparent,
            borderRadius: BorderRadius.circular(14),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: AppColors.tabShadow,
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}