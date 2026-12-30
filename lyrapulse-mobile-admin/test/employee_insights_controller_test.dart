// import 'dart:async';

// import 'package:dio/dio.dart';
// import 'package:flutter_test/flutter_test.dart';
// import 'package:lyra_admin/app/modules/employee_management/controllers/employee_insights_controller.dart';
// import 'package:lyra_admin/app/modules/employee_management/models/attendance_day_model.dart';
// import 'package:lyra_admin/app/modules/employee_management/models/employee_model.dart';
// import 'package:lyra_admin/app/modules/employee_management/services/employee_management_api.dart';

// void main() {
//   test('loads attendance for the selected employee ID', () async {
//     final api = _EmployeeManagementApi({
//       'data': {
//         'employee': {'id': 42},
//         'can_edit': true,
//         'branch_id': 9,
//         'dates': [
//           {
//             'date': '2026-12-16',
//             'classification': 'FD',
//             'classification_display': 'Full Day',
//             'working_seconds': 28800,
//             'break_seconds': 1800,
//             'editable': true,
//             'sessions': [],
//           },
//         ],
//       },
//     });
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42);

//     await controller.loadInsights();

//     expect(api.attendanceLogEmployeeIds, [42]);
//     expect(controller.attendanceDays, hasLength(1));
//     expect(controller.attendanceDays.single.status, 'full day');
//     expect(controller.attendanceDays.single.workingSeconds, 28800);
//     expect(controller.canEditSelectedDate, isFalse);
//     expect(controller.errorMessage.value, isEmpty);
//   });

//   test('loads the selected date detail with the selected employee ID',
//       () async {
//     final api = _EmployeeManagementApi({
//       'data': {
//         'employee': {'id': 42},
//         'dates': [],
//       },
//     });
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = DateTime(2026, 12, 16);

//     await controller.loadSelectedDate();

//     expect(api.attendanceDetailRequests, [(42, '2026-12-16')]);
//     expect(controller.selectedDayDetails['employee']['id'], 42);
//   });

//   test('does not expose attendance records for a different employee', () async {
//     final api = _EmployeeManagementApi({
//       'data': {
//         'employee': {'id': 99},
//         'dates': [
//           {
//             'date': '2026-12-16',
//             'classification': 'FD',
//             'classification_display': 'Full Day',
//             'editable': false,
//             'sessions': [],
//           },
//         ],
//       },
//     });
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42);

//     await controller.loadInsights();

//     expect(controller.attendanceDays, isEmpty);
//     expect(
//       controller.errorMessage.value,
//       contains('different employee'),
//     );
//   });

//   test('uses check-ins, approved leave, and scoped holidays for calendar days',
//       () async {
//     final now = DateTime.now();
//     final month = DateTime(now.year, now.month - 1);
//     final dateFor = (int day) => DateTime(month.year, month.month, day);
//     final dates = [
//       dateFor(2),
//       dateFor(3),
//       dateFor(4),
//       dateFor(5),
//       dateFor(6),
//       dateFor(7),
//       dateFor(8),
//     ];
//     final api = _EmployeeManagementApi({
//       'data': {
//         'employee': {'id': 42},
//         'branch_id': 9,
//         'dates': [
//           for (final date in dates)
//             {
//               'date': _dateOnly(date),
//               'classification': date.day == 8 ? 'WO' : 'A',
//               'classification_display': date.day == 8 ? 'Week Off' : 'Absent',
//               'first_punch_at':
//                   date.day == 3 ? _dateTime(date, 9).toIso8601String() : null,
//               'sessions': [],
//             },
//         ],
//       },
//     })
//       ..leaveApprovalsResponse = {
//         'data': {
//           'count': 2,
//           'page': 1,
//           'page_size': 100,
//           'results': [
//             {
//               'employee_code': 'EMP-42',
//               'status': 'APPROVED',
//               'start_date': _dateOnly(dateFor(2)),
//               'end_date': _dateOnly(dateFor(2)),
//             },
//             {
//               'employee_code': 'EMP-42',
//               'status': 'APPROVED',
//               'start_date': _dateOnly(dateFor(6)),
//               'end_date': _dateOnly(dateFor(6)),
//             },
//           ],
//         },
//       }
//       ..holidayResponse = {
//         'data': {
//           'count': 3,
//           'results': [
//             {
//               'organization_id': 5,
//               'branch_id': null,
//               'holiday_date': _dateOnly(dateFor(4)),
//             },
//             {
//               'organization_id': 5,
//               'branch_id': 9,
//               'holiday_date': _dateOnly(dateFor(6)),
//             },
//             {
//               'organization_id': 5,
//               'branch_id': 77,
//               'holiday_date': _dateOnly(dateFor(7)),
//             },
//           ],
//         },
//       };
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedMonth.value = month;

//     await controller.loadInsights();

//     expect(api.leaveApprovalRequests, [(1, 100, 'EMP-42')]);
//     expect(controller.calendarStatusCategoryForDate(dateFor(2)), 'leave');
//     expect(controller.calendarStatusCategoryForDate(dateFor(3)), 'present');
//     expect(controller.calendarStatusCategoryForDate(dateFor(4)), 'holiday');
//     expect(controller.calendarStatusCategoryForDate(dateFor(5)), 'absent');
//     expect(controller.calendarStatusCategoryForDate(dateFor(6)), 'conflict');
//     expect(controller.calendarStatusCategoryForDate(dateFor(7)), 'absent');
//     expect(controller.calendarStatusCategoryForDate(dateFor(8)), 'absent');
//   });

//   test('does not treat an invalid check-in timestamp as Present', () {
//     final day = AttendanceDayModel.fromJson({
//       'date': '2026-12-16',
//       'first_punch_at': 'not-a-timestamp',
//       'sessions': [],
//     });

//     expect(day.hasCheckIn, isFalse);
//   });

//   test('filters selected month and counts each API attendance date once',
//       () async {
//     final controller = EmployeeInsightsController(_EmployeeManagementApi([]));
//     final now = DateTime.now();
//     final currentMonth = DateTime(now.year, now.month);
//     final previousMonth = DateTime(now.year, now.month - 1);
//     controller.attendanceDays.addAll([
//       AttendanceDayModel(
//         date: DateTime(currentMonth.year, currentMonth.month, 4),
//         status: 'present',
//         checkIn:
//             _dateTime(DateTime(currentMonth.year, currentMonth.month, 4), 9)
//                 .toIso8601String(),
//       ),
//       AttendanceDayModel(
//         date: DateTime(currentMonth.year, currentMonth.month, 4),
//         status: 'late',
//       ),
//       AttendanceDayModel(
//         date: DateTime(currentMonth.year, currentMonth.month, 5),
//         status: 'on leave',
//       ),
//       AttendanceDayModel(
//         date: DateTime(previousMonth.year, previousMonth.month, 2),
//         status: 'absent',
//       ),
//     ]);

//     expect(controller.selectedMonthDays, hasLength(3));
//     expect(
//       controller.selectedMonthStatusCounts,
//       {'present': 1, 'leave': 1},
//     );

//     controller.selectedMonth.value = previousMonth;

//     expect(controller.selectedMonthDays, hasLength(1));
//     expect(controller.selectedMonthStatusCounts, {'absent': 1});
//   });

//   test('reports when the assigned shift duration is completed', () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: 8 * 60 * 60,
//       checkIn: _dateTime(date, 9),
//       checkOut: _dateTime(date, 17),
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42);

//     await controller.loadInsights();

//     final day = controller.dayFor(date)!;
//     expect(controller.statusCategoryForDay(day), 'present');
//     expect(controller.hasLateForDay(day), isFalse);
//     expect(controller.isFullShiftComplete(day), isTrue);
//   });

//   test('marks a check-in after assigned shift start as Late', () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: null,
//       checkIn: _dateTime(date, 9).add(const Duration(minutes: 1)),
//       checkOut: null,
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42);

//     await controller.loadInsights();

//     final day = controller.dayFor(date)!;
//     expect(controller.statusCategoryForDay(day), 'present');
//     expect(controller.hasLateForDay(day), isTrue);
//     expect(controller.selectedMonthStatusCounts['late'], 1);
//   });

//   test('uses the employee assigned seven-hour shift duration', () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: 7 * 60 * 60,
//       checkIn: _dateTime(date, 9),
//       checkOut: _dateTime(date, 16),
//       scheduledSeconds: 7 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '16:00:00',
//     );
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42);

//     await controller.loadInsights();

//     final day = controller.dayFor(date)!;
//     expect(controller.statusCategoryForDay(day), 'present');
//     expect(controller.isFullShiftComplete(day), isTrue);
//   });

//   test('shows punch error after shift end when completed duration is short',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: 5 * 60 * 60,
//       checkIn: _dateTime(date, 9),
//       checkOut: _dateTime(date, 14),
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42);

//     await controller.loadInsights();

//     final day = controller.dayFor(date)!;
//     expect(controller.statusCategoryForDay(day), 'present');
//     expect(controller.hasPunchErrorForDay(day), isTrue);
//     expect(controller.isFullShiftComplete(day), isFalse);
//   });

//   test('does not show punch error for an open session before shift end',
//       () async {
//     final date = DateTime.now();
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: null,
//       checkIn: _dateTime(date, 9),
//       checkOut: null,
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final controller = EmployeeInsightsController(
//       api,
//       clock: () => DateTime(date.year, date.month, date.day, 12),
//     )..employee.value = _employee(42);

//     await controller.loadInsights();

//     final day = controller.dayFor(date)!;
//     expect(controller.statusCategoryForDay(day), 'present');
//     expect(controller.hasPunchErrorForDay(day), isFalse);
//     expect(controller.isFullShiftComplete(day), isFalse);
//   });

//   test('shows punch error for an incomplete open session after shift end',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: null,
//       checkIn: _dateTime(date, 13),
//       checkOut: null,
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final controller = EmployeeInsightsController(
//       api,
//       clock: () => DateTime(date.year, date.month, date.day, 18),
//     )..employee.value = _employee(42);

//     await controller.loadInsights();

//     final day = controller.dayFor(date);
//     expect(controller.statusCategoryForDay(day), 'present');
//     expect(controller.hasPunchErrorForDay(day), isTrue);
//   });

//   test('keeps scheduled days without check-in Absent', () {
//     final controller = EmployeeInsightsController(_EmployeeManagementApi([]));
//     final day = AttendanceDayModel.fromJson({
//       'date': '2026-12-16',
//       'classification': 'A',
//       'classification_display': 'Absent',
//       'sessions': [],
//     });

//     expect(controller.statusCategoryForDay(day), 'absent');
//     expect(controller.hasPunchErrorForDay(day), isFalse);
//   });

//   test('uses the assigned duration when Full Day was manually regularized',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: null,
//       checkIn: _dateTime(date, 9),
//       checkOut: null,
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final dayJson = api.attendanceLogResponse['data']['dates'][0] as Map;
//     dayJson['classification'] = 'FD';
//     dayJson['classification_display'] = 'Full Day';
//     dayJson['adjusted'] = true;
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42);

//     await controller.loadInsights();
//     controller.selectedDate.value = date;

//     expect(controller.isSelectedFullDayRegularized, isTrue);
//     expect(controller.assignedShiftDurationSecondsFor(date), 8 * 60 * 60);
//   });

//   test('Full Day hours use the assigned shift and legacy unpaid break',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: null,
//       checkIn: _dateTime(date, 9),
//       checkOut: null,
//       scheduledSeconds: 12 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final log = api.attendanceLogResponse['data'] as Map;
//     final dayJson = log['dates'][0] as Map;
//     dayJson
//       ..['classification'] = 'FD'
//       ..['classification_display'] = 'Full Day'
//       ..['adjusted'] = true;
//     final shiftDay = api.shiftDetailsById[7]['data']['schedule_history'][0]
//         ['days'][0] as Map;
//     shiftDay
//       ..['end_time'] = '18:00:00'
//       ..['break_start_time'] = '13:00:00'
//       ..['break_end_time'] = '14:00:00';
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     await controller.loadSelectedDate();

//     expect(api.attendancePolicyRequests, [(42, _dateOnly(date))]);
//     expect(controller.selectedFullDayWorkingSeconds, 8 * 60 * 60);
//     expect(controller.selectedFullDayBreakSeconds, 60 * 60);
//   });

//   test('Full Day hours follow policy paid and unpaid break rules', () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: null,
//       checkIn: _dateTime(date, 9),
//       checkOut: null,
//       scheduledSeconds: 12 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final dayJson = (api.attendanceLogResponse['data']['dates'][0] as Map);
//     dayJson
//       ..['classification'] = 'FD'
//       ..['classification_display'] = 'Full Day'
//       ..['adjusted'] = true;
//     final shiftDay = api.shiftDetailsById[7]['data']['schedule_history'][0]
//         ['days'][0] as Map;
//     shiftDay['end_time'] = '18:00:00';
//     api.attendancePolicyResponse = {
//       'data': {
//         'employee_id': 42,
//         'work_date': _dateOnly(date),
//         'resolved': true,
//         'version': {
//           'breaks': [
//             {
//               'shift_id': 7,
//               'break_type': 'UNPAID',
//               'start_time': '13:00:00',
//               'end_time': '14:00:00',
//               'is_active': true,
//             },
//             {
//               'shift_id': 7,
//               'break_type': 'PAID',
//               'start_time': '10:30:00',
//               'end_time': '10:45:00',
//               'is_active': true,
//             },
//             {
//               'shift_id': null,
//               'break_type': 'UNPAID',
//               'start_time': '12:00:00',
//               'end_time': '14:00:00',
//               'is_active': true,
//             },
//           ],
//         },
//       },
//     };
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     await controller.loadSelectedDate();

//     expect(controller.selectedFullDayWorkingSeconds, 8 * 60 * 60);
//     expect(controller.selectedFullDayBreakSeconds, 75 * 60);
//   });

//   test('Full Day hours use the historical assignment for its selected date',
//       () async {
//     final today = DateTime.now();
//     final date = DateTime(today.year, today.month, today.day - 2);
//     final laterDate = date.add(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: null,
//       checkIn: _dateTime(date, 9),
//       checkOut: null,
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     (api.attendanceLogResponse['data']['dates'][0] as Map)
//       ..['classification'] = 'FD'
//       ..['classification_display'] = 'Full Day'
//       ..['adjusted'] = true;
//     api.shiftHistoryResponse = {
//       'data': {
//         'total_pages': 1,
//         'results': [
//           {
//             'effective_from': _dateOnly(laterDate),
//             'effective_to': null,
//             'week_off_days': [],
//             'shift': {'id': 8},
//           },
//           {
//             'effective_from': '2020-01-01',
//             'effective_to': _dateOnly(date),
//             'week_off_days': [],
//             'shift': {'id': 7},
//           },
//         ],
//       },
//     };
//     final weekday = const [
//       'MONDAY',
//       'TUESDAY',
//       'WEDNESDAY',
//       'THURSDAY',
//       'FRIDAY',
//       'SATURDAY',
//       'SUNDAY',
//     ][date.weekday - 1];
//     api.shiftDetailsById[8] = {
//       'data': {
//         'id': 8,
//         'schedule_history': [
//           {
//             'effective_from': '2020-01-01',
//             'days': [
//               {
//                 'weekday': weekday,
//                 'is_working': true,
//                 'start_time': '08:00:00',
//                 'end_time': '20:00:00',
//                 'ends_next_day': false,
//                 'scheduled_working_seconds': 12 * 60 * 60,
//               },
//             ],
//           },
//         ],
//       },
//     };
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     await controller.loadSelectedDate();

//     expect(controller.selectedFullDayWorkingSeconds, 8 * 60 * 60);
//     expect(controller.selectedFullDayBreakSeconds, 0);
//   });

//   test('Full Day adjustment credits eight hours on an overnight shift',
//       () async {
//     final today = DateTime.now();
//     final date = DateTime(today.year, today.month, today.day - 1);
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: null,
//       checkIn: _dateTime(date, 22),
//       checkOut: null,
//       scheduledSeconds: 7 * 60 * 60 + 30 * 60,
//       shiftStart: '22:00:00',
//       shiftEnd: '06:00:00',
//     );
//     (api.attendanceLogResponse['data']['dates'][0] as Map)
//       ..['classification'] = 'FD'
//       ..['classification_display'] = 'Full Day'
//       ..['adjusted'] = true;
//     final shiftDay = api.shiftDetailsById[7]['data']['schedule_history'][0]
//         ['days'][0] as Map;
//     shiftDay
//       ..['ends_next_day'] = true
//       ..['break_start_time'] = '02:00:00'
//       ..['break_end_time'] = '02:30:00';
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     await controller.loadSelectedDate();

//     expect(controller.selectedFullDayWorkingSeconds, 8 * 60 * 60);
//     expect(controller.selectedFullDayBreakSeconds, 30 * 60);
//   });

//   test('Full Day adjustment credits eight hours when shift times are missing',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: 12 * 60 * 60,
//       checkIn: _dateTime(date, 9),
//       checkOut: _dateTime(date, 21),
//       scheduledSeconds: 12 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '21:00:00',
//     );
//     (api.attendanceLogResponse['data']['dates'][0] as Map)
//       ..['classification'] = 'FD'
//       ..['classification_display'] = 'Full Day'
//       ..['adjusted'] = true;
//     final shiftDay = api.shiftDetailsById[7]['data']['schedule_history'][0]
//         ['days'][0] as Map;
//     shiftDay.remove('start_time');
//     shiftDay.remove('end_time');
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     await controller.loadSelectedDate();

//     expect(controller.selectedFullDayWorkingSeconds, 8 * 60 * 60);
//     expect(controller.selectedFullDayBreakSeconds, isNull);
//     expect(controller.attendanceActionError.value, isEmpty);
//   });

//   test('Full Day action uses adjustment API and refreshes date details',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: null,
//       checkIn: _dateTime(date, 9),
//       checkOut: null,
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final log = api.attendanceLogResponse['data'] as Map;
//     log['can_edit'] = true;
//     (log['dates'][0] as Map)['editable'] = true;
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     final applied = await controller.applyAttendanceAction('FD');

//     expect(applied, isTrue);
//     expect(api.attendanceAdjustmentRequests.single['code'], 'FD');
//     expect(api.attendanceAdjustmentRequests.single['employeeId'], 42);
//     expect(api.attendanceDetailRequests, contains((42, _dateOnly(date))));
//     expect(controller.selectedFullDayWorkingSeconds, 8 * 60 * 60);
//     expect(
//         controller.attendanceActionMessage.value, 'Full Day has been marked.');
//   });

//   test('Absent correction overrides punches and delete restores Present',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: 8 * 60 * 60,
//       checkIn: _dateTime(date, 9),
//       checkOut: _dateTime(date, 17),
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final log = api.attendanceLogResponse['data'] as Map;
//     log['can_edit'] = true;
//     (log['dates'][0] as Map)['editable'] = true;
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     expect(controller.calendarStatusCategoryForDate(date), 'present');

//     expect(await controller.applyAttendanceAction('A'), isTrue);
//     expect(controller.calendarStatusCategoryForDate(date), 'absent');
//     expect(controller.statusCategoryForDay(controller.selectedAttendanceDay),
//         'absent');
//     expect(controller.hasPunchErrorForDay(controller.selectedAttendanceDay),
//         isFalse);

//     api.adjustmentRestoreCode = 'FD';
//     expect(await controller.removeSelectedAttendanceAdjustment(), isTrue);
//     expect(controller.calendarStatusCategoryForDate(date), 'present');
//   });

//   test('Leave correction overrides the calendar without removing HR Leave',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: null,
//       checkIn: _dateTime(date, 9),
//       checkOut: null,
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     )..leaveApprovalsResponse = {
//         'data': {
//           'count': 1,
//           'page': 1,
//           'page_size': 100,
//           'results': [
//             {
//               'employee_code': 'EMP-42',
//               'status': 'APPROVED',
//               'start_date': _dateOnly(date),
//               'end_date': _dateOnly(date),
//             },
//           ],
//         },
//       };
//     final log = api.attendanceLogResponse['data'] as Map;
//     log['can_edit'] = true;
//     final day = log['dates'][0] as Map;
//     day
//       ..['editable'] = true
//       ..remove('first_punch_at')
//       ..remove('last_punch_at')
//       ..['sessions'] = [];
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     expect(controller.calendarStatusCategoryForDate(date), 'leave');

//     expect(await controller.applyAttendanceAction('FD'), isTrue);
//     expect(controller.calendarStatusCategoryForDate(date), 'present');
//     expect(controller.approvedLeaveDates,
//         contains(DateTime(date.year, date.month, date.day)));

//     api.adjustmentRestoreCode = 'LV';
//     expect(await controller.removeSelectedAttendanceAdjustment(), isTrue);
//     expect(controller.calendarStatusCategoryForDate(date), 'leave');
//     expect(controller.approvedLeaveDates,
//         contains(DateTime(date.year, date.month, date.day)));
//   });

//   test('removing Full Day restores punches and refreshes selected date',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: 5 * 60 * 60,
//       checkIn: _dateTime(date, 9),
//       checkOut: _dateTime(date, 14),
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final log = api.attendanceLogResponse['data'] as Map;
//     log['can_edit'] = true;
//     final dayJson = log['dates'][0] as Map;
//     dayJson['editable'] = true;
//     dayJson['classification'] = 'FD';
//     dayJson['classification_display'] = 'Full Day';
//     dayJson['adjusted'] = true;
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     expect(controller.isSelectedFullDayRegularized, isTrue);

//     final removed = await controller.removeSelectedAttendanceAdjustment();

//     expect(removed, isTrue);
//     expect(api.fullDayDeleteRequests, [(42, _dateOnly(date))]);
//     expect(controller.isSelectedFullDayRegularized, isFalse);
//     expect(controller.selectedAttendanceDay!.hasCheckIn, isTrue);
//     expect(controller.selectedDayDetails['sessions'], isNotEmpty);
//     expect(api.attendanceDetailRequests, contains((42, _dateOnly(date))));
//     expect(
//       controller.attendanceActionMessage.value,
//       'Attendance correction removed. Original attendance restored.',
//     );
//   });

//   test('removing Full Day restores Absent when there were no punches',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: null,
//       checkIn: _dateTime(date, 9),
//       checkOut: null,
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final log = api.attendanceLogResponse['data'] as Map;
//     log['can_edit'] = true;
//     final dayJson = log['dates'][0] as Map;
//     dayJson
//       ..['editable'] = true
//       ..['classification'] = 'FD'
//       ..['classification_display'] = 'Full Day'
//       ..['adjusted'] = true
//       ..['first_punch_at'] = null
//       ..['last_punch_at'] = null
//       ..['sessions'] = [];
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     expect(controller.isSelectedFullDayRegularized, isTrue);

//     final removed = await controller.removeSelectedAttendanceAdjustment();

//     expect(removed, isTrue);
//     expect(controller.isSelectedFullDayRegularized, isFalse);
//     expect(controller.selectedAttendanceDay!.status, 'absent');
//     expect(controller.selectedAttendanceDay!.hasCheckIn, isFalse);
//     expect(controller.selectedDayDetails['sessions'], isEmpty);
//     expect(api.attendanceDetailRequests, contains((42, _dateOnly(date))));
//     expect(controller.attendanceActionMessage.value, isNotEmpty);
//   });

//   test('failed Full Day delete keeps the card state and displays API error',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: 5 * 60 * 60,
//       checkIn: _dateTime(date, 9),
//       checkOut: _dateTime(date, 14),
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final log = api.attendanceLogResponse['data'] as Map;
//     log['can_edit'] = true;
//     final dayJson = log['dates'][0] as Map;
//     dayJson
//       ..['editable'] = true
//       ..['classification'] = 'FD'
//       ..['classification_display'] = 'Full Day'
//       ..['adjusted'] = true;
//     api.fullDayDeleteError = DioException(
//       requestOptions: RequestOptions(path: '/attendance/admin/42/adjustments/'),
//       response: Response<dynamic>(
//         requestOptions:
//             RequestOptions(path: '/attendance/admin/42/adjustments/'),
//         statusCode: 404,
//         data: {
//           'detail': 'No manual attendance correction exists for this date.'
//         },
//       ),
//     );
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     final removed = await controller.removeSelectedAttendanceAdjustment();

//     expect(removed, isFalse);
//     expect(controller.isSelectedFullDayRegularized, isTrue);
//     expect(
//       controller.attendanceActionError.value,
//       'No manual attendance correction exists for this date.',
//     );
//     expect(controller.attendanceActionMessage.value, isEmpty);
//   });

//   test('does not send another Full Day delete while one is in flight',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: 5 * 60 * 60,
//       checkIn: _dateTime(date, 9),
//       checkOut: _dateTime(date, 14),
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final log = api.attendanceLogResponse['data'] as Map;
//     log['can_edit'] = true;
//     final dayJson = log['dates'][0] as Map;
//     dayJson
//       ..['editable'] = true
//       ..['classification'] = 'FD'
//       ..['classification_display'] = 'Full Day'
//       ..['adjusted'] = true;
//     final deleteGate = Completer<void>();
//     api.fullDayDeleteGate = deleteGate;
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     final firstDelete = controller.removeSelectedAttendanceAdjustment();

//     expect(controller.isAttendanceActionBusy.value, isTrue);
//     expect(await controller.removeSelectedAttendanceAdjustment(), isFalse);
//     expect(api.fullDayDeleteRequests, [(42, _dateOnly(date))]);

//     deleteGate.complete();
//     expect(await firstDelete, isTrue);
//   });

//   test('Leave action uses the admin leave API and refreshes selected date',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: null,
//       checkIn: _dateTime(date, 9),
//       checkOut: null,
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final log = api.attendanceLogResponse['data'] as Map;
//     log['can_edit'] = true;
//     final dayJson = log['dates'][0] as Map;
//     dayJson
//       ..['editable'] = true
//       ..['sessions'] = []
//       ..['first_punch_at'] = null
//       ..['last_punch_at'] = null;
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     final marked = await controller.markLeaveForSelectedDate(
//       leaveType: ' annual ',
//       duration: 'FULL_DAY',
//       reason: ' Approved leave ',
//     );

//     expect(marked, isTrue);
//     expect(api.leaveMarkRequests.single, {
//       'employeeId': 42,
//       'startDate': _dateOnly(date),
//       'endDate': _dateOnly(date),
//       'leaveType': 'ANNUAL',
//       'duration': 'FULL_DAY',
//       'reason': 'Approved leave',
//     });
//     expect(controller.statusCategoryForDay(controller.selectedAttendanceDay),
//         'leave');
//     expect(api.attendanceDetailRequests, contains((42, _dateOnly(date))));
//     expect(controller.attendanceActionMessage.value,
//         'Leave marked for this date.');
//   });

//   test('calculates hours from shift times when the derived duration is absent',
//       () async {
//     final date = DateTime.now().subtract(const Duration(days: 1));
//     final api = _configuredApi(
//       date: date,
//       workedSeconds: 8 * 60 * 60,
//       checkIn: _dateTime(date, 9),
//       checkOut: _dateTime(date, 17),
//       scheduledSeconds: 8 * 60 * 60,
//       shiftStart: '09:00:00',
//       shiftEnd: '17:00:00',
//     );
//     final shiftDay = api.shiftDetailsById[7]['data']['schedule_history'][0]
//         ['days'][0] as Map;
//     shiftDay.remove('scheduled_working_seconds');
//     (api.attendanceLogResponse['data']['dates'][0] as Map)
//       ..['classification'] = 'FD'
//       ..['classification_display'] = 'Full Day'
//       ..['adjusted'] = true;
//     final controller = EmployeeInsightsController(api)
//       ..employee.value = _employee(42)
//       ..selectedDate.value = date;

//     await controller.loadInsights();
//     await controller.loadSelectedDate();

//     expect(controller.errorMessage.value, isEmpty);
//     expect(controller.selectedFullDayWorkingSeconds, 8 * 60 * 60);
//     expect(controller.selectedFullDayBreakSeconds, 0);
//   });
// }

// _EmployeeManagementApi _configuredApi({
//   required DateTime date,
//   required int? workedSeconds,
//   required DateTime checkIn,
//   required DateTime? checkOut,
//   required int scheduledSeconds,
//   required String shiftStart,
//   required String shiftEnd,
// }) {
//   final dateValue = _dateOnly(date);
//   final weekday = const [
//     'MONDAY',
//     'TUESDAY',
//     'WEDNESDAY',
//     'THURSDAY',
//     'FRIDAY',
//     'SATURDAY',
//     'SUNDAY',
//   ][date.weekday - 1];
//   final api = _EmployeeManagementApi({
//     'data': {
//       'employee': {'id': 42},
//       'dates': [
//         {
//           'date': dateValue,
//           'classification_display': 'Present',
//           'first_punch_at': checkIn.toIso8601String(),
//           'last_punch_at': checkOut?.toIso8601String(),
//           'working_seconds': workedSeconds,
//           'sessions': [
//             {
//               'check_in_at': checkIn.toIso8601String(),
//               'check_out_at': checkOut?.toIso8601String(),
//               'working_seconds': workedSeconds,
//             },
//           ],
//         },
//       ],
//     },
//   });
//   api.shiftHistoryResponse = {
//     'data': {
//       'total_pages': 1,
//       'results': [
//         {
//           'effective_from': '2020-01-01',
//           'effective_to': null,
//           'week_off_days': [],
//           'shift': {'id': 7},
//         },
//       ],
//     },
//   };
//   api.shiftDetailsById[7] = {
//     'data': {
//       'id': 7,
//       'schedule_history': [
//         {
//           'effective_from': '2020-01-01',
//           'days': [
//             {
//               'weekday': weekday,
//               'is_working': true,
//               'start_time': shiftStart,
//               'end_time': shiftEnd,
//               'ends_next_day': false,
//               'scheduled_working_seconds': scheduledSeconds,
//             },
//           ],
//         },
//       ],
//     },
//   };
//   return api;
// }

// DateTime _dateTime(DateTime date, int hour) =>
//     DateTime(date.year, date.month, date.day, hour);

// String _dateOnly(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
//     '${date.month.toString().padLeft(2, '0')}-'
//     '${date.day.toString().padLeft(2, '0')}';

// EmployeeModel _employee(int id) => EmployeeModel(
//       id: id,
//       name: 'Selected Employee',
//       employeeCode: 'EMP-$id',
//       designation: 'Admin',
//       status: 'Active',
//     );

// class _EmployeeManagementApi extends EmployeeManagementApi {
//   _EmployeeManagementApi(this.attendanceLogResponse) : super(Dio());

//   dynamic attendanceLogResponse;
//   dynamic leaveApprovalsResponse = {
//     'data': {'count': 0, 'page': 1, 'page_size': 100, 'results': []},
//   };
//   dynamic holidayResponse = {
//     'data': {'count': 0, 'results': []},
//   };
//   final leaveApprovalRequests = <(int, int, String)>[];
//   dynamic shiftHistoryResponse = {
//     'data': {'total_pages': 1, 'results': []},
//   };
//   final shiftDetailsById = <int, dynamic>{};
//   final attendanceLogEmployeeIds = <int>[];
//   final attendanceDetailRequests = <(int, String?)>[];
//   final attendancePolicyRequests = <(int, String)>[];
//   dynamic attendancePolicyResponse;
//   final attendanceAdjustmentRequests = <Map<String, dynamic>>[];
//   final fullDayDeleteRequests = <(int, String)>[];
//   Completer<void>? fullDayDeleteGate;
//   Object? fullDayDeleteError;
//   String adjustmentRestoreCode = 'A';
//   final leaveMarkRequests = <Map<String, dynamic>>[];

//   @override
//   Future<dynamic> getEmployee(int employeeId) async => {
//         'data': {
//           'id': employeeId,
//           'full_name': 'Selected Employee',
//           'employee_code': 'EMP-$employeeId',
//           'branch': 9,
//           'organization': 5,
//         },
//       };

//   @override
//   Future<dynamic> getAttendance(int employeeId, {String? date}) async {
//     attendanceDetailRequests.add((employeeId, date));
//     final data = attendanceLogResponse['data'] as Map;
//     final dates = data['dates'] as List;
//     final day = dates.cast<Map>().firstWhere(
//           (item) => item['date'] == date,
//           orElse: () => const {},
//         );
//     return {
//       'data': {
//         'employee': {'id': employeeId},
//         'attendance_date': date,
//         'status': day['classification_display'] ?? 'ABSENT',
//         'working_seconds': day['working_seconds'],
//         'sessions': day['sessions'] ?? [],
//       },
//     };
//   }

//   @override
//   Future<dynamic> resolveAttendancePolicy({
//     required int employeeId,
//     required String workDate,
//   }) async {
//     attendancePolicyRequests.add((employeeId, workDate));
//     return attendancePolicyResponse ??
//         {
//           'data': {
//             'employee_id': employeeId,
//             'work_date': workDate,
//             'resolved': false,
//           },
//         };
//   }

//   @override
//   Future<dynamic> applyAttendanceAdjustment({
//     required int employeeId,
//     required String attendanceDate,
//     required String code,
//     required String reason,
//   }) async {
//     attendanceAdjustmentRequests.add({
//       'employeeId': employeeId,
//       'attendanceDate': attendanceDate,
//       'code': code,
//       'reason': reason,
//     });
//     final data = attendanceLogResponse['data'] as Map;
//     final days = data['dates'] as List;
//     final day = days.cast<Map>().firstWhere(
//           (item) => item['date'] == attendanceDate,
//         );
//     day
//       ..['classification'] = code
//       ..['classification_display'] = switch (code) {
//         'FD' => 'Full Day',
//         'A' => 'Absent',
//         'HD' => 'Half Day',
//         _ => code,
//       }
//       ..['adjusted'] = true;
//     if (code == 'FD') {
//       day['credited_working_seconds'] = 8 * 60 * 60;
//     } else {
//       day.remove('credited_working_seconds');
//     }
//     return {
//       'success': true,
//       'message': 'Saved 1 attendance adjustment.',
//       'data': {'saved': 1},
//     };
//   }

//   @override
//   Future<dynamic> removeAttendanceAdjustment({
//     required int employeeId,
//     required String attendanceDate,
//   }) async {
//     fullDayDeleteRequests.add((employeeId, attendanceDate));
//     await fullDayDeleteGate?.future;
//     if (fullDayDeleteError != null) throw fullDayDeleteError!;
//     final data = attendanceLogResponse['data'] as Map;
//     final days = data['dates'] as List;
//     final day = days.cast<Map>().firstWhere(
//           (item) => item['date'] == attendanceDate,
//         );
//     day
//       ..remove('adjusted')
//       ..remove('credited_working_seconds')
//       ..['classification'] = adjustmentRestoreCode
//       ..['classification_display'] = switch (adjustmentRestoreCode) {
//         'FD' => 'Full Day',
//         'A' => 'Absent',
//         'LV' => 'Leave',
//         _ => adjustmentRestoreCode,
//       };
//     return {
//       'success': true,
//       'message': 'Manual attendance correction removed.',
//       'data': {
//         'employee_id': employeeId,
//         'attendance_date': attendanceDate,
//         'restored_code': adjustmentRestoreCode,
//       },
//     };
//   }

//   @override
//   Future<dynamic> markEmployeeLeave({
//     required int employeeId,
//     required String startDate,
//     required String endDate,
//     required String leaveType,
//     required String duration,
//     required String reason,
//   }) async {
//     leaveMarkRequests.add({
//       'employeeId': employeeId,
//       'startDate': startDate,
//       'endDate': endDate,
//       'leaveType': leaveType,
//       'duration': duration,
//       'reason': reason,
//     });
//     final data = attendanceLogResponse['data'] as Map;
//     final days = data['dates'] as List;
//     final day = days.cast<Map>().firstWhere(
//           (item) => item['date'] == startDate,
//         );
//     day
//       ..['classification'] = 'LV'
//       ..['classification_display'] = 'Leave';
//     return {
//       'success': true,
//       'message': 'Leave marked for the selected date.',
//       'data': {'status': 'APPROVED'},
//     };
//   }

//   @override
//   Future<dynamic> getAttendanceLog({
//     required int employeeId,
//     int? branchId,
//     required String startDate,
//     required String endDate,
//     required String selectedDate,
//   }) async {
//     attendanceLogEmployeeIds.add(employeeId);
//     return attendanceLogResponse;
//   }

//   @override
//   Future<dynamic> getLeaveApprovals({
//     required int page,
//     required int pageSize,
//     required String search,
//   }) async {
//     leaveApprovalRequests.add((page, pageSize, search));
//     return leaveApprovalsResponse;
//   }

//   @override
//   Future<dynamic> getAttendanceHolidays() async => holidayResponse;

//   @override
//   Future<dynamic> getShiftHistory(
//     int employeeId, {
//     int? page,
//     int? pageSize,
//   }) async =>
//       shiftHistoryResponse;

//   @override
//   Future<dynamic> getShift(int shiftId) async =>
//       shiftDetailsById[shiftId] ??
//       {
//         'data': {'id': shiftId, 'schedule_history': []},
//       };
// }
