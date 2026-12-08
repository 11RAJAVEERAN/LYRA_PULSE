import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../attendance/attendance_view.dart';
import '../employees/employees_view.dart';
import '../more/more_view.dart';
import 'dashboard_controller.dart';
import 'home_tab.dart';

class DashboardView extends GetView<DashboardController> {
  const DashboardView({super.key});

  @override
  Widget build(BuildContext context) {
    final tabs = [const HomeTab(), const EmployeesView(), const AttendanceView(), const MoreView()];
    return Obx(() => Scaffold(
          body: IndexedStack(index: controller.tabIndex.value, children: tabs),
          bottomNavigationBar: NavigationBar(
            selectedIndex: controller.tabIndex.value,
            onDestinationSelected: (i) => controller.tabIndex.value = i,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Employees'),
              NavigationDestination(icon: Icon(Icons.fact_check_outlined), selectedIcon: Icon(Icons.fact_check), label: 'Attendance'),
              NavigationDestination(icon: Icon(Icons.grid_view), label: 'More'),
            ],
          ),
        ));
  }
}
