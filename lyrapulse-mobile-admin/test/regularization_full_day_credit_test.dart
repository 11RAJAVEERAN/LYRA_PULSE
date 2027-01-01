import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyra_admin/app/modules/employee_management/controllers/employee_insights_controller.dart';
import 'package:lyra_admin/app/modules/employee_management/models/attendance_day_model.dart';
import 'package:lyra_admin/app/modules/employee_management/models/employee_model.dart';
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

  test('selected-date detail confirms Full Day when the month log is stale',
      () {
    final controller = EmployeeInsightsController(
      EmployeeManagementApi(Dio()),
    )
      ..selectedDate.value = DateTime(2026, 12, 30)
      ..selectedDayDetails.addAll({
        'status': 'PRESENT',
        'credited_working_seconds': 28800,
      })
      ..attendanceDays.add(
        AttendanceDayModel.fromJson({
          'date': '2026-12-30',
          'classification': 'A',
          'adjusted': false,
        }),
      );

    expect(controller.isSelectedFullDayRegularized, isTrue);
  });

  test('Full Day confirmation refreshes calendar and credited hours', () async {
    final date = DateTime.now().subtract(const Duration(days: 1));
    final dateText = '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    const creditedSeconds = 27900;
    final api = _SavingFullDayApi(
      attendanceDate: dateText,
      creditedSeconds: creditedSeconds,
    );
    final controller = EmployeeInsightsController(api)
      ..employee.value = const EmployeeModel(
        id: 42,
        name: 'Selected Employee',
        employeeCode: 'EMP-42',
        designation: 'Admin',
        status: 'Active',
      )
      ..selectedDate.value = date
      ..attendanceLog.value = {'can_edit': true}
      ..attendanceDays.add(
        AttendanceDayModel.fromJson({
          'date': dateText,
          'classification': 'A',
          'editable': true,
        }),
      );

    final applied = await controller.applyAttendanceAction('FD');
    expect(
      applied,
      isTrue,
      reason: controller.attendanceActionError.value,
    );
    expect(api.saveRequests, 1);
    expect(controller.selectedAttendanceDay?.raw['classification'], 'FD');
    expect(controller.isSelectedFullDayRegularized, isTrue);
    expect(controller.selectedFullDayWorkingSeconds, creditedSeconds);
    expect(
      controller.attendanceActionMessage.value,
      'Full Day has been marked.',
    );

    final reopened = EmployeeInsightsController(api)
      ..employee.value = const EmployeeModel(
        id: 42,
        name: 'Selected Employee',
        employeeCode: 'EMP-42',
        designation: 'Admin',
        status: 'Active',
      )
      ..selectedDate.value = date;
    await reopened.loadSelectedDate();
    expect(reopened.isSelectedFullDayRegularized, isTrue);
    expect(reopened.selectedFullDayWorkingSeconds, creditedSeconds);
  });

  test('Full Day save is not successful when GET omits its saved credit',
      () async {
    final date = DateTime.now().subtract(const Duration(days: 1));
    final dateText = '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    final api = _SavingFullDayApi(
      attendanceDate: dateText,
      creditedSeconds: 27900,
      includeCredit: false,
    );
    final controller = EmployeeInsightsController(api)
      ..employee.value = const EmployeeModel(
        id: 42,
        name: 'Selected Employee',
        employeeCode: 'EMP-42',
        designation: 'Admin',
        status: 'Active',
      )
      ..selectedDate.value = date
      ..attendanceLog.value = {'can_edit': true}
      ..attendanceDays.add(
        AttendanceDayModel.fromJson({
          'date': dateText,
          'classification': 'A',
          'editable': true,
        }),
      );

    expect(await controller.applyAttendanceAction('FD'), isFalse);
    expect(
      controller.attendanceActionError.value,
      contains('credited_working_seconds'),
    );
    expect(controller.attendanceActionMessage.value, isEmpty);
  });

  test('Full Day save shows the backend missing-shift validation error',
      () async {
    final date = DateTime.now().subtract(const Duration(days: 1));
    final controller = EmployeeInsightsController(_RejectedAdjustmentApi())
      ..employee.value = const EmployeeModel(
        id: 42,
        name: 'Selected Employee',
        employeeCode: 'EMP-42',
        designation: 'Admin',
        status: 'Active',
      )
      ..selectedDate.value = date
      ..attendanceLog.value = {'can_edit': true}
      ..attendanceDays.add(
        AttendanceDayModel.fromJson({
          'date': '${date.year.toString().padLeft(4, '0')}-'
              '${date.month.toString().padLeft(2, '0')}-'
              '${date.day.toString().padLeft(2, '0')}',
          'classification': 'A',
          'editable': true,
        }),
      );

    expect(await controller.applyAttendanceAction('FD'), isFalse);
    expect(
      controller.attendanceActionError.value,
      contains('valid working shift'),
    );
  });
}

class _SavingFullDayApi extends EmployeeManagementApi {
  _SavingFullDayApi({
    required this.attendanceDate,
    required this.creditedSeconds,
    this.includeCredit = true,
  }) : super(Dio());

  final String attendanceDate;
  final int creditedSeconds;
  final bool includeCredit;
  bool _saved = false;
  int saveRequests = 0;

  @override
  Future<dynamic> getAttendanceLog({
    required int employeeId,
    int? branchId,
    required String startDate,
    required String endDate,
    required String selectedDate,
  }) async {
    final code = _saved ? 'FD' : 'A';
    return {
      'data': {
        'employee': {'id': employeeId},
        'can_edit': true,
        'dates': [
          {
            'date': attendanceDate,
            'classification': code,
            'classification_display': _saved ? 'Full Day' : 'Absent',
            'adjusted': _saved,
            'editable': true,
            if (_saved && includeCredit)
              'credited_working_seconds': creditedSeconds,
            'calculation': {'primary_status': code},
          },
        ],
      },
    };
  }

  @override
  Future<dynamic> getAttendanceHolidays() async => {
        'data': {'count': 0, 'results': []},
      };

  @override
  Future<dynamic> getLeaveApprovals({
    required int page,
    required int pageSize,
    required String search,
  }) async =>
      {
        'data': {
          'count': 0,
          'page': page,
          'page_size': pageSize,
          'results': [],
        },
      };

  @override
  Future<dynamic> getAttendance(int employeeId, {String? date}) async => {
        'data': {
          'employee': {'id': employeeId},
          'attendance_date': date,
          'status': _saved ? 'PRESENT' : 'ABSENT',
          if (_saved && includeCredit)
            'credited_working_seconds': creditedSeconds,
        },
      };

  @override
  Future<dynamic> applyAttendanceAdjustment({
    required int employeeId,
    required String attendanceDate,
    required String code,
    required String reason,
  }) async {
    saveRequests++;
    _saved = true;
    return {
      'success': true,
      'data': {'saved': 1},
    };
  }
}

class _RejectedAdjustmentApi extends EmployeeManagementApi {
  _RejectedAdjustmentApi() : super(Dio());

  @override
  Future<dynamic> applyAttendanceAdjustment({
    required int employeeId,
    required String attendanceDate,
    required String code,
    required String reason,
  }) async {
    final requestOptions = RequestOptions(path: '/attendance/adjustments');
    throw DioException(
      requestOptions: requestOptions,
      response: Response(
        requestOptions: requestOptions,
        statusCode: 400,
        data: {
          'message': 'Request failed',
          'errors': {
            'attendance_date': [
              'A valid working shift must be assigned for this date.',
            ],
          },
        },
      ),
    );
  }
}
