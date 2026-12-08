import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/helpers.dart';
import '../../routes/app_routes.dart';
import 'employees_controller.dart';

class EmployeesView extends GetView<EmployeesController> {
  const EmployeesView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Employees')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onSubmitted: controller.search,
              decoration: const InputDecoration(
                  hintText: 'Search name / phone', prefixIcon: Icon(Icons.search)),
            ),
          ),
          Expanded(
            child: Obx(() {
              if (controller.loading.value) {
                return const Center(child: CircularProgressIndicator());
              }
              if (controller.items.isEmpty) {
                return const Center(child: Text('Employees illa'));
              }
              return RefreshIndicator(
                onRefresh: controller.load,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: controller.items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final e = controller.items[i];
                    final name = '${pick(e, ['name', 'full_name', 'first_name'], '-')}';
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(child: Text(name.isEmpty ? '?' : name[0].toUpperCase())),
                        title: Text(name),
                        subtitle: Text('${pick(e, ['employee_code', 'emp_code', 'phone'], '')}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Get.toNamed(Routes.employeeDetail, arguments: e['id']),
                      ),
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
