import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/formatters.dart';
import '../../core/utils/helpers.dart';
import '../../core/widgets/list_state_view.dart';
import '../../core/widgets/master_tile.dart';
import 'departments_controller.dart';

class DepartmentsView extends GetView<DepartmentsController> {
  const DepartmentsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Departments')),
      body: ListStateView(
        controller: controller,
        emptyTitle: 'No departments found',
        emptyIcon: Icons.apartment,
        itemBuilder: (e) => MasterTile(
          item: e,
          icon: Icons.apartment,
          subtitle: textOf(pick(e, ['code', 'description'], '')),
        ),
      ),
    );
  }
}
