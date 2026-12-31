import 'package:flutter_test/flutter_test.dart';
import 'package:lyra_admin/app/modules/employee_management/controllers/employee_insights_controller.dart';
import 'package:lyra_admin/app/modules/employee_management/models/attendance_day_model.dart';
import 'package:lyra_admin/app/modules/employee_management/services/employee_management_api.dart';

void main() {
  test('uses the backend calculation status instead of a legacy full-day code',
      () {
    final day = AttendanceDayModel.fromJson({
      'date': '2026-12-16',
      'classification': 'FD',
      'working_seconds': 4 * 60 * 60,
      'calculation': {
        'primary_status': 'A',
        'scheduled_net_work_minutes': 540,
        'actual_work_seconds': 4 * 60 * 60,
        'net_work_seconds': 4 * 60 * 60,
        'is_late': true,
        'is_missing_punch': false,
        'review_reasons': <String>[],
      },
    });

    expect(day.status, 'a');
    expect(EmployeeInsightsController.statusCategory(day.status), 'absent');
    expect(day.scheduledWorkingSeconds, 540 * 60);
    expect(day.isLate, isTrue);
  });

  test('exposes backend missing-punch and insufficient-hours findings', () {
    final day = AttendanceDayModel.fromJson({
      'date': '2026-12-16',
      'classification': 'REVIEW',
      'calculation': {
        'primary_status': 'REVIEW',
        'is_late': false,
        'is_missing_punch': true,
        'review_reasons': [
          'MISSING_PUNCH',
          'MINIMUM_WORKING_DURATION_NOT_MET',
        ],
      },
    });

    expect(day.status, 'review');
    expect(EmployeeInsightsController.statusCategory(day.status), 'incomplete');
    expect(day.hasMissingPunch, isTrue);
    expect(
      day.hasCalculationReason('MINIMUM_WORKING_DURATION_NOT_MET'),
      isTrue,
    );
  });

  test('calendar status stays incomplete until the backend returns FD', () {
    final controller = EmployeeInsightsController(_EmployeeManagementApiFake());
    final date = DateTime(2026, 12, 16);
    final partialDay = AttendanceDayModel.fromJson({
      'date': '2026-12-16',
      'first_punch_at': '2026-12-16T10:00:00+05:30',
      'classification': 'FD',
      'calculation': {
        'primary_status': 'A',
        'is_late': true,
        'is_missing_punch': false,
        'review_reasons': <String>[],
      },
    });
    controller.attendanceDays.add(partialDay);

    expect(controller.calendarStatusCategoryForDate(date), 'absent');
    expect(controller.hasLateForDay(partialDay), isTrue);

    final completedDay = AttendanceDayModel.fromJson({
      'date': '2026-12-17',
      'classification': 'A',
      'calculation': {
        'primary_status': 'FD',
        'is_late': false,
        'is_missing_punch': false,
        'review_reasons': <String>[],
      },
    });
    controller.attendanceDays.add(completedDay);

    expect(
      controller.calendarStatusCategoryForDate(DateTime(2026, 12, 17)),
      'present',
    );
  });
}

class _EmployeeManagementApiFake extends Fake
    implements EmployeeManagementApi {}
