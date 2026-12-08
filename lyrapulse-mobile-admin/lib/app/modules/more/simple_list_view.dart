import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';

/// Branches / Shifts / Departments / Designations - ella list screen-um idhe reuse.
class SimpleListView extends StatefulWidget {
  const SimpleListView({super.key});
  @override
  State<SimpleListView> createState() => _SimpleListViewState();
}

class _SimpleListViewState extends State<SimpleListView> {
  final args = Get.arguments as Map;
  List<Map<String, dynamic>> items = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      items = await Get.find<AdminRepository>().list(args['endpoint']);
    } catch (e) {
      showError(e);
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(args['title'])),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
              ? const Center(child: Text('Data illa'))
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => Card(
                    child: ListTile(
                      title: Text('${pick(items[i], ['name', 'title', 'employee_name'], 'ID ${items[i]['id']}')}'),
                      subtitle: Text('${pick(items[i], ['code', 'address', 'start_time', 'status'], '')}'),
                    ),
                  ),
                ),
    );
  }
}
