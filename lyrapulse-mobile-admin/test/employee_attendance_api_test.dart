// import 'package:dio/dio.dart';
// import 'package:flutter_test/flutter_test.dart';
// import 'package:lyra_admin/app/modules/employee_management/services/employee_management_api.dart';

// void main() {
//   test('uses the verified attendance log query contract', () async {
//     final requests = <RequestOptions>[];
//     final api = _api(requests);

//     await api.getAttendanceLog(
//       employeeId: 42,
//       branchId: 7,
//       startDate: '2026-12-01',
//       endDate: '2026-12-17',
//       selectedDate: '2026-12-17',
//     );

//     expect(requests.single.path, '/api/v1/attendance/admin/log/');
//     expect(
//       requests.single.queryParameters,
//       {
//         'employee_id': 42,
//         'branch_id': 7,
//         'start_date': '2026-12-01',
//         'end_date': '2026-12-17',
//         'selected_date': '2026-12-17',
//       },
//     );
//   });

//   test('uses the verified per-day endpoint and date query', () async {
//     final requests = <RequestOptions>[];
//     final api = _api(requests);

//     await api.getAttendance(42, date: '2026-12-17');

//     expect(requests.single.path, '/api/v1/attendance/admin/42/');
//     expect(requests.single.queryParameters, {'date': '2026-12-17'});
//   });

//   test('sends only backend-supported punch and classification fields',
//       () async {
//     final requests = <RequestOptions>[];
//     final api = _api(requests);

//     await api.addAttendancePunch(
//       employeeId: 42,
//       branchId: 7,
//       attendanceDate: '2026-12-17',
//       action: 'CHECK_IN',
//       time: '09:15',
//       reason: 'Added from mobile attendance insights',
//     );
//     await api.applyAttendanceAdjustment(
//       employeeId: 42,
//       attendanceDate: '2026-12-17',
//       code: 'HD',
//       reason: 'Regularization from mobile attendance insights',
//     );

//     expect(requests[0].path, '/api/v1/attendance/admin/log/punches/');
//     expect(requests[0].data, {
//       'employee_id': 42,
//       'branch_id': 7,
//       'attendance_date': '2026-12-17',
//       'action': 'CHECK_IN',
//       'time': '09:15',
//       'reason': 'Added from mobile attendance insights',
//     });
//     expect(
//       requests[1].path,
//       '/api/v1/attendance/admin/bulk-adjustments/save/',
//     );
//     expect(requests[1].data, {
//       'changes': [
//         {
//           'employee_id': 42,
//           'attendance_date': '2026-12-17',
//           'code': 'HD',
//           'reason': 'Regularization from mobile attendance insights',
//         },
//       ],
//     });
//   });
// }

// EmployeeManagementApi _api(List<RequestOptions> requests) {
//   final dio = Dio(BaseOptions(baseUrl: 'https://attendance.test'));
//   dio.interceptors.add(
//     InterceptorsWrapper(
//       onRequest: (options, handler) {
//         requests.add(options);
//         handler.resolve(
//           Response(
//             requestOptions: options,
//             data: {'success': true, 'data': {}},
//           ),
//         );
//       },
//     ),
//   );
//   return EmployeeManagementApi(dio);
// }
