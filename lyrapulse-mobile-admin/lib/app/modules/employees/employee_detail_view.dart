import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';

class EmployeeDetailView extends StatefulWidget {
  const EmployeeDetailView({super.key});
  @override
  State<EmployeeDetailView> createState() => _EmployeeDetailViewState();
}

class _EmployeeDetailViewState extends State<EmployeeDetailView> {
  final _repo = Get.find<AdminRepository>();
  Map<String, dynamic>? data;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      data = await _repo.employee(Get.arguments as int);
    } catch (e) {
      showError(e);
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Employee')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : data == null
              ? const Center(child: Text('Load aagala'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: data!.entries
                      .where((e) => e.value is! Map && e.value is! List)
                      .map((e) => Card(
                            child: ListTile(
                              title: Text(e.key.replaceAll('_', ' ')),
                              subtitle: Text('${e.value ?? '-'}'),
                            ),
                          ))
                      .toList(),
                ),
    );
  }
}
