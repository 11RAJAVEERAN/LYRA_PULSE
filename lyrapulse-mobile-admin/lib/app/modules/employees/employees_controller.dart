import '../../core/base/base_list_controller.dart';

class EmployeesController extends BaseListController {
  @override
  Future<List<Map<String, dynamic>>> fetch() => repo.employees();
}
