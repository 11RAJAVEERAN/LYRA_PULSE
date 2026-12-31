import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyra_admin/app/modules/employee_management/controllers/employee_insights_controller.dart';
import 'package:lyra_admin/app/modules/employee_management/models/attendance_day_model.dart';
import 'package:lyra_admin/app/modules/employee_management/services/employee_management_api.dart';

void main() {
  test('Full Day display uses backend credit and never actual-time fallback',
      () {
    final controller = EmployeeInsightsController(
      EmployeeManagementApi(Dio()),
    )
      ..selectedDate.value = DateTime(2026, 12, 30)
      ..selectedDayDetails['credited_working_seconds'] = null
      ..attendanceDays.add(
        AttendanceDayModel.fromJson({
          'date': '2026-12-30',
          'classification': 'FD',
          'adjusted': true,
          'working_seconds': 3600,
          'credited_working_seconds': null,
        }),
      );

    expect(controller.selectedFullDayWorkingSeconds, isNull);

    controller.selectedDayDetails['credited_working_seconds'] = 27000;
    expect(controller.selectedFullDayWorkingSeconds, 27000);

    controller.selectedDayDetails['credited_working_seconds'] = 28800;
    expect(controller.selectedFullDayWorkingSeconds, 28800);
    expect(controller.isSelectedFullDayRegularized, isTrue);
  });
}
