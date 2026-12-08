import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/api_endpoints.dart';
import '../../data/repositories/admin_repository.dart';
import '../../routes/app_routes.dart';

class MoreView extends StatelessWidget {
  const MoreView({super.key});

  @override
  Widget build(BuildContext context) {
    void open(String title, String endpoint) =>
        Get.toNamed(Routes.simpleList, arguments: {'title': title, 'endpoint': endpoint});

    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _tile(Icons.business, 'Branches', () => open('Branches', ApiEndpoints.branches)),
          _tile(Icons.access_time, 'Shifts', () => open('Shifts', ApiEndpoints.shifts)),
          _tile(Icons.apartment, 'Departments', () => open('Departments', ApiEndpoints.departments)),
          _tile(Icons.badge, 'Designations', () => open('Designations', ApiEndpoints.designations)),
          _tile(Icons.lock_clock, 'Attendance Permissions',
              () => open('Attendance Permissions', ApiEndpoints.attendancePermissions)),
          const SizedBox(height: 16),
          _tile(Icons.logout, 'Logout', () async {
            await Get.find<AdminRepository>().logout();
            Get.offAllNamed(Routes.login);
          }, color: Colors.red),
        ],
      ),
    );
  }

  Widget _tile(IconData i, String t, VoidCallback onTap, {Color? color}) => Card(
        child: ListTile(
          leading: Icon(i, color: color),
          title: Text(t, style: TextStyle(color: color)),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
}
