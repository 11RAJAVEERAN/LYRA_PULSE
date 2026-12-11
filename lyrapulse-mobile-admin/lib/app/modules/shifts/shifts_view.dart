import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/helpers.dart';
import '../../core/widgets/list_state_view.dart';
import '../../core/widgets/master_tile.dart';
import 'shifts_controller.dart';

class ShiftsView extends GetView<ShiftsController> {
  const ShiftsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Shifts')),
      body: ListStateView(
        controller: controller,
        emptyTitle: 'No shifts found',
        emptyIcon: Icons.access_time_filled,
        itemBuilder: (e) => MasterTile(
          item: e,
          icon: Icons.access_time_filled,
          subtitle: _timeRange(e),
        ),
      ),
    );
  }
}

String _timeRange(Map<String, dynamic> e) {
  final s = pick(e, ['start_time', 'start']);
  final t = pick(e, ['end_time', 'end']);
  if (s == null && t == null) return '';
  return '${fmtTime(s)} - ${fmtTime(t)}';
}
