import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../attendance/attendance_view.dart';
import '../employees/employees_view.dart';
import '../home/home_view.dart';
import '../more/more_view.dart';
import 'main_controller.dart';

class MainView extends GetView<MainController> {
  const MainView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() => PopScope(
          canPop: controller.tabIndex.value == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) controller.changeTab(0);
          },
          child: Scaffold(
            body: IndexedStack(
              index: controller.tabIndex.value,
              children: const [
                HomeView(),
                EmployeesView(),
                AttendanceView(),
                MoreView(),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: controller.tabIndex.value,
              onDestinationSelected: controller.changeTab,
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard),
                    label: 'Home'),
                NavigationDestination(
                    icon: Icon(Icons.people_outline),
                    selectedIcon: Icon(Icons.people),
                    label: 'Employees'),
                NavigationDestination(
                    icon: Icon(Icons.fact_check_outlined),
                    selectedIcon: Icon(Icons.fact_check),
                    label: 'Attendance'),
                NavigationDestination(
                    icon: Icon(Icons.grid_view_outlined),
                    selectedIcon: Icon(Icons.grid_view),
                    label: 'More'),
              ],
            ),
          ),
        ));
  }
}
