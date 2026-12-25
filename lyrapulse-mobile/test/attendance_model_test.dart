import 'package:flutter_test/flutter_test.dart';
import 'package:lyrapulse_mobile/core/utils/formatters.dart';
import 'package:lyrapulse_mobile/data/models/attendance_model.dart';

void main() {
  group('TodayAttendance.fromJson', () {
    test('allows Check In during a break but refreshes a completed state first', () {
      expect(AttendanceState.onBreak.allowsCheckIn, isTrue);
      expect(AttendanceState.onBreak.mayNeedCheckInRefresh, isFalse);
      expect(AttendanceState.checkedOut.allowsCheckIn, isFalse);
      expect(AttendanceState.checkedOut.mayNeedCheckInRefresh, isTrue);
      expect(AttendanceState.checkedIn.allowsCheckOut, isTrue);
    });

    test('resumes completed same-day shifts without treating unassigned or overnight shifts as eligible', () {
      final today = TodayAttendance.fromJson({
        'attendance_date': '2026-10-18',
        'state': 'CHECKED_OUT',
        'check_out_at': '2026-10-18T17:30:00+05:30',
      });
      final assignment = <String, dynamic>{
        'effective_from': '2026-10-01',
        'effective_to': null,
        'start_time': '09:30:00',
        'end_time': '17:30:00',
      };
      expect(today.canResumeCompletedShift(assignment), isTrue);
      expect(today.canResumeCompletedShift({}), isFalse);
      final overnight = TodayAttendance.fromJson({
        'attendance_date': '2026-10-18',
        'state': 'CHECKED_OUT',
        'check_out_at': '2026-10-19T06:00:00+05:30',
      });
      expect(overnight.canResumeCompletedShift(assignment), isFalse);
      expect(today.canResumeCompletedShift({...assignment, 'start_time': '22:00:00', 'end_time': '06:00:00'}), isFalse);
      expect(today.canResumeCompletedShift({...assignment, 'effective_from': '2026-10-19'}), isFalse);
      expect(TodayAttendance(state: AttendanceState.checkedIn).canResumeCompletedShift(assignment), isFalse);
    });

    test('parses a not-checked-in day', () {
      final today = TodayAttendance.fromJson({
        'attendance_date': '2026-10-18',
        'state': 'NOT_CHECKED_IN',
        'check_in_at': null,
        'check_out_at': null,
      });
      expect(today.state, AttendanceState.notCheckedIn);
      expect(today.checkInAt, isNull);
      expect(today.checkOutAt, isNull);
    });

    test('parses check-in and check-out timestamps', () {
      final today = TodayAttendance.fromJson({
        'attendance_date': '2026-10-18',
        'state': 'CHECKED_OUT',
        'check_in_at': '2026-10-18T03:58:00Z',
        'check_out_at': '2026-10-18T12:28:00Z',
      });
      expect(today.state, AttendanceState.checkedOut);
      expect(today.checkOutAt!.difference(today.checkInAt!), const Duration(hours: 8, minutes: 30));
    });

    test('unknown state falls back to not checked in', () {
      expect(AttendanceState.parse('SOMETHING_ELSE'), AttendanceState.notCheckedIn);
      expect(AttendanceState.parse(null), AttendanceState.notCheckedIn);
    });

    test('parses an active break state', () {
      final today = TodayAttendance.fromJson({
        'attendance_date': '2026-10-18',
        'state': 'ON_BREAK',
        'check_in_at': '2026-10-18T03:58:00Z',
        'check_out_at': '2026-10-18T07:58:00Z',
        'sessions': [
          {
            'id': 1,
            'check_in_at': '2026-10-18T03:58:00Z',
            'check_out_at': '2026-10-18T07:58:00Z',
          }
        ],
      });
      expect(today.state, AttendanceState.onBreak);
      expect(today.sessions, hasLength(1));
    });
  });

  group('LocationVerification.fromJson', () {
    test('parses an outside-radius result', () {
      final result = LocationVerification.fromJson({
        'verified': false,
        'branch': {'id': 3, 'name': 'Head Office'},
        'distance_meters': 412.5,
        'allowed_radius_meters': 150,
        'accuracy_meters': 12.0,
      });
      expect(result.verified, isFalse);
      expect(result.branchName, 'Head Office');
      expect(result.distanceMeters, 412.5);
      expect(result.allowedRadiusMeters, 150);
    });
  });

  group('DailyAttendanceDetail.fromJson', () {
    test('parses multiple sessions, day totals and the assigned shift', () {
      final detail = DailyAttendanceDetail.fromJson({
        'attendance_date': '2026-11-01',
        'classification': 'FD',
        'adjusted': false,
        'working_seconds': 36300,
        'break_seconds': 3300,
        'shift': {
          'name': 'General',
          'start_time': '08:00:00',
          'end_time': '18:00:00',
        },
        'sessions': [
          {
            'check_in_at': '2026-11-01T10:00:00+05:30',
            'check_out_at': '2026-11-01T11:00:00+05:30',
          },
          {
            'check_in_at': '2026-11-01T11:55:00+05:30',
            'check_out_at': '2026-11-01T21:00:00+05:30',
          },
        ],
      });
      expect(detail.attendanceDate, DateTime(2026, 11, 1));
      expect(detail.sessions, hasLength(2));
      expect(detail.workingSeconds, 36300);
      expect(detail.breakSeconds, 3300);
      expect(detail.shiftStart, '08:00:00');
    });
  });

  group('Formatters', () {
    test('durationHms and durationShort', () {
      expect(Formatters.durationHms(const Duration(hours: 1, minutes: 5, seconds: 9)), '01:05:09');
      expect(Formatters.durationShort(const Duration(hours: 7, minutes: 5)), '7h 05m');
    });

    test('time12 handles midnight, noon and missing values', () {
      expect(Formatters.time12(DateTime(2026, 10, 18, 0, 5)), '12:05 AM');
      expect(Formatters.time12(DateTime(2026, 10, 18, 12, 30)), '12:30 PM');
      expect(Formatters.time12(null), '--:--');
    });

    test('distance switches to km', () {
      expect(Formatters.distance(120.4), '120 m');
      expect(Formatters.distance(1400), '1.4 km');
    });
  });
}
