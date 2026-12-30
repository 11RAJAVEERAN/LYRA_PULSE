// import 'package:flutter_test/flutter_test.dart';
// import 'package:lyra_admin/app/modules/home/home_controller.dart';

// void main() {
//   group('attendanceStateLabel', () {
//     test('maps an open backend session to Working', () {
//       expect(
//         attendanceStateLabel({
//           'state': 'CHECKED_IN',
//           'has_check_in': true,
//           'check_in_at': '2026-12-16T09:00:00+05:30',
//           'check_out_at': null,
//         }),
//         'Working',
//       );
//     });

//     test('maps a checked-out backend session to On Break', () {
//       expect(
//         attendanceStateLabel({
//           'state': 'CHECKED_OUT',
//           'sessions': [
//             {
//               'check_in_at': '2026-12-16T09:00:00+05:30',
//               'check_out_at': '2026-12-16T12:00:00+05:30',
//             },
//           ],
//         }),
//         'On Break',
//       );
//     });

//     test('uses the latest session after multiple check-in/out sessions', () {
//       final sessions = [
//         {
//           'check_in_at': '2026-12-16T09:00:00+05:30',
//           'check_out_at': '2026-12-16T12:00:00+05:30',
//         },
//         {
//           'check_in_at': '2026-12-16T12:30:00+05:30',
//           'check_out_at': null,
//         },
//       ];

//       expect(
//         attendanceStateLabel({
//           'state': 'CHECKED_IN',
//           'sessions': sessions,
//         }),
//         'Working',
//       );
//       expect(
//         attendanceStateLabel({
//           'state': 'CHECKED_OUT',
//           'sessions': sessions.take(1).toList(),
//         }),
//         'On Break',
//       );
//     });

//     test('recognizes an employee who checked in on the selected day', () {
//       expect(
//         attendanceHasCheckIn({
//           'attendance_date': '2026-12-16',
//           'check_in_at': '2026-12-16T09:00:00+05:30',
//         }),
//         isTrue,
//       );
//       expect(attendanceHasCheckIn({'state': 'NOT_CHECKED_IN'}), isFalse);
//     });
//   });
// }
