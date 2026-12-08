import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/helpers.dart';
import 'dashboard_controller.dart';

class HomeTab extends GetView<DashboardController> {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: Obx(() {
        if (controller.loading.value) {
          return const Center(child: CircularProgressIndicator());
        }
        final s = controller.summary;
        // Summary response key names: backend-oda match panni inga maathunga.
        final cards = <_Stat>[
          _Stat('Total', pick(s, ['total_employees', 'total'], 0), Icons.groups, Colors.indigo),
          _Stat('Present', pick(s, ['present', 'present_count'], 0), Icons.check_circle, Colors.green),
          _Stat('Absent', pick(s, ['absent', 'absent_count'], 0), Icons.cancel, Colors.red),
          _Stat('Late', pick(s, ['late', 'late_count'], 0), Icons.schedule, Colors.orange),
        ];
        return RefreshIndicator(
          onRefresh: controller.load,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Hello, ${pick(controller.admin, ['name', 'full_name', 'phone'], 'Admin')}',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.5,
                children: cards.map((c) => _StatCard(c)).toList(),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _Stat {
  final String label;
  final dynamic value;
  final IconData icon;
  final Color color;
  _Stat(this.label, this.value, this.icon, this.color);
}

class _StatCard extends StatelessWidget {
  final _Stat s;
  const _StatCard(this.s);

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(s.icon, color: s.color),
              Text('${s.value}', style: Theme.of(context).textTheme.headlineSmall),
              Text(s.label),
            ],
          ),
        ),
      );
}
