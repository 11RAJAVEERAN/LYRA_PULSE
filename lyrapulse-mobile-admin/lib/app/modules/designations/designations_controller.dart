import '../../core/base/base_list_controller.dart';
import '../../core/constants/api_endpoints.dart';

class DesignationsController extends BaseListController {
  @override
  Future<List<Map<String, dynamic>>> fetch() => repo.list(ApiEndpoints.designations);
}
