import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyra_admin/app/modules/employee_management/controllers/employee_insights_controller.dart';
import 'package:lyra_admin/app/modules/employee_management/models/attendance_day_model.dart';
import 'package:lyra_admin/app/modules/employee_management/models/employee_model.dart';
import 'package:lyra_admin/app/modules/employee_management/services/employee_management_api.dart';

void main() {
  test('loads attendance for the selected employee ID', () async {
    final api = _EmployeeManagementApi({
      'data': {
        'employee': {'id': 42},
        'can_edit': true,
        'branch_id': 9,
        'dates': [
          {
            'date': '2026-12-16',
            'classification': 'FD',
            'classification_display': 'Full Day',
            'working_seconds': 28800,
            'break_seconds': 1800,
            'editable': true,
            'sessions': [],
          },
        ],
      },
    });
    final controller = EmployeeInsightsController(api)
      ..employee.value = _employee(42);

    await controller.loadInsights();

    expect(api.attendanceLogEmployeeIds, [42]);
    expect(controller.attendanceDays, hasLength(1));
    expect(controller.attendanceDays.single.status, 'full day');
    expect(controller.attendanceDays.single.workingSeconds, 28800);
    expect(controller.canEditSelectedDate, isFalse);
    expect(controller.errorMessage.value, isEmpty);
  });

  test('loads the selected date detail with the selected employee ID',
      () async {
    final api = _EmployeeManagementApi({
      'data': {
        'employee': {'id': 42},
        'dates': [],
      },
    });
    final controller = EmployeeInsightsController(api)
      ..employee.value = _employee(42)
      ..selectedDate.value = DateTime(2026, 12, 16);

    await controller.loadSelectedDate();

    expect(api.attendanceDetailRequests, [(42, '2026-12-16')]);
    expect(controller.selectedDayDetails['employee']['id'], 42);
  });

  test('does not expose attendance records for a different employee', () async {
    final api = _EmployeeManagementApi({
      'data': {
        'employee': {'id': 99},
        'dates': [
          {
            'date': '2026-12-16',
            'classification': 'FD',
            'classification_display': 'Full Day',
            'editable': false,
            'sessions': [],
          },
        ],
      },
    });
    final controller = EmployeeInsightsController(api)
      ..employee.value = _employee(42);

    await controller.loadInsights();

    expect(controller.attendanceDays, isEmpty);
    expect(
      controller.errorMessage.value,
      contains('different employee'),
    );
  });

  test('filters selected month and counts each API attendance date once',
      () async {
    final controller = EmployeeInsightsController(_EmployeeManagementApi([]));
    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month);
    final previousMonth = DateTime(now.year, now.month - 1);
    controller.attendanceDays.addAll([
      AttendanceDayModel(
        date: DateTime(currentMonth.year, currentMonth.month, 4),
        status: 'present',
      ),
      AttendanceDayModel(
        date: DateTime(currentMonth.year, currentMonth.month, 4),
        status: 'late',
      ),
      AttendanceDayModel(
        date: DateTime(currentMonth.year, currentMonth.month, 5),
        status: 'on leave',
      ),
      AttendanceDayModel(
        date: DateTime(previousMonth.year, previousMonth.month, 2),
        status: 'absent',
      ),
    ]);

    expect(controller.selectedMonthDays, hasLength(3));
    expect(
      controller.selectedMonthStatusCounts,
      {'present': 1, 'leave': 1},
    );

    controller.selectedMonth.value = previousMonth;

    expect(controller.selectedMonthDays, hasLength(1));
    expect(controller.selectedMonthStatusCounts, {'absent': 1});
  });
}

EmployeeModel _employee(int id) => EmployeeModel(
      id: id,
      name: 'Selected Employee',
      employeeCode: 'EMP-$id',
      designation: 'Admin',
      status: 'Active',
    );

class _EmployeeManagementApi extends EmployeeManagementApi {
  _EmployeeManagementApi(this.attendanceLogResponse) : super(Dio());

  dynamic attendanceLogResponse;
  final attendanceLogEmployeeIds = <int>[];
  final attendanceDetailRequests = <(int, String?)>[];

  @override
  Future<dynamic> getEmployee(int employeeId) async => {
        'data': {'id': employeeId, 'full_name': 'Selected Employee'},
      };

  @override
  Future<dynamic> getAttendance(int employeeId, {String? date}) async {
    attendanceDetailRequests.add((employeeId, date));
    return {
      'data': {
        'employee': {'id': employeeId},
        'attendance_date': date,
        'status': 'ABSENT',
        'sessions': [],
      },
    };
  }

  @override
  Future<dynamic> getAttendanceLog({
    required int employeeId,
    int? branchId,
    required String startDate,
    required String endDate,
    required String selectedDate,
  }) async {
    attendanceLogEmployeeIds.add(employeeId);
    return attendanceLogResponse;
  }
}
