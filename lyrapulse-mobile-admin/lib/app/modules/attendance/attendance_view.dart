import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/helpers.dart';
import 'attendance_controller.dart';

class AttendanceView extends GetView<AttendanceController> {
  const AttendanceView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance'),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month),
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: controller.date.value,
                firstDate: DateTime(2023),
                lastDate: DateTime.now(),
              );
              if (d != null) controller.setDate(d);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Obx(() => Padding(
                padding: const EdgeInsets.all(12),
                child: Text('Date: ${controller.dateStr}',
                    style: Theme.of(context).textTheme.titleMedium),
              )),
          Expanded(
            child: Obx(() {
              if (controller.loading.value) {
                return const Center(child: CircularProgressIndicator());
              }
              if (controller.items.isEmpty) {
                return const Center(child: Text('Records illa'));
              }
              return RefreshIndicator(
                onRefresh: controller.load,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: controller.items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final a = controller.items[i];
                    final status = '${pick(a, ['status'], '-')}';
                    return Card(
                      child: ListTile(
                        title: Text('${pick(a, ['employee_name', 'name'], 'Employee')}'),
                        subtitle: Text(
                            'In: ${pick(a, ['check_in', 'check_in_time'], '--')}   Out: ${pick(a, ['check_out', 'check_out_time'], '--')}'),
                        trailing: Chip(label: Text(status)),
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
