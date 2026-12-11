import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/helpers.dart';
import '../../core/widgets/list_state_view.dart';
import '../../core/widgets/master_tile.dart';
import 'designations_controller.dart';

class DesignationsView extends GetView<DesignationsController> {
  const DesignationsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Designations')),
      body: ListStateView(
        controller: controller,
        emptyTitle: 'No designations found',
        emptyIcon: Icons.badge,
        itemBuilder: (e) => MasterTile(
          item: e,
          icon: Icons.badge,
          subtitle: textOf(pick(e, ['code', 'description'], '')),
        ),
      ),
    );
  }
}
