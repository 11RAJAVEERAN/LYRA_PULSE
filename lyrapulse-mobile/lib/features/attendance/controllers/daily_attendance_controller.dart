import 'package:get/get.dart';

import '../../../data/models/attendance_model.dart';
import '../../../data/repositories/attendance_repository.dart';

class DailyAttendanceController extends GetxController {
  DailyAttendanceController(this._repository, this.date);

  final AttendanceRepository _repository;
  final DateTime date;
  final detail = Rxn<DailyAttendanceDetail>();
  final isLoading = false.obs;
  final errorMessage = RxnString();
  bool _requestInFlight = false;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    if (_requestInFlight) return;
    _requestInFlight = true;
    isLoading.value = true;
    errorMessage.value = null;
    try {
      detail.value = await _repository.fetchAttendanceDay(date);
    } on AttendanceFailure catch (failure) {
      errorMessage.value = failure.message;
    } catch (_) {
      errorMessage.value = 'Attendance details could not be loaded. Please try again.';
    } finally {
      _requestInFlight = false;
      isLoading.value = false;
    }
  }
}
