import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/helpers.dart';
import '../../core/widgets/list_state_view.dart';
import '../../core/widgets/master_tile.dart';
import 'branches_controller.dart';

class BranchesView extends GetView<BranchesController> {
  const BranchesView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Branches')),
      body: ListStateView(
        controller: controller,
        emptyTitle: 'No branches found',
        emptyIcon: Icons.business,
        itemBuilder: (e) => MasterTile(
          item: e,
          icon: Icons.business,
          subtitle: textOf(pick(e, ['address', 'city', 'code'], '')),
        ),
      ),
    );
  }
}
