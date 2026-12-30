// import 'dart:convert';
// import 'dart:io';

// import 'package:dio/dio.dart';
// import 'package:flutter_test/flutter_test.dart';
// import 'package:flutter/services.dart';
// import 'package:get_storage/get_storage.dart';
// import 'package:lyra_admin/app/core/network/api_client.dart';
// import 'package:lyra_admin/app/core/storage/token_storage.dart';
// import 'package:lyra_admin/app/data/repositories/admin_repository.dart';

// void main() {
//   TestWidgetsFlutterBinding.ensureInitialized();

//   setUpAll(() async {
//     TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
//         .setMockMethodCallHandler(
//       const MethodChannel('plugins.flutter.io/path_provider'),
//       (_) async => Directory.systemTemp.path,
//     );
//     await GetStorage.init();
//   });

//   test('loads all attendance and approved leave pages from existing APIs',
//       () async {
//     final adapter = _DashboardAdapter();
//     final tokens = TokenStorage();
//     final api = ApiClient(tokens)..dio.httpClientAdapter = adapter;
//     final repository = AdminRepository(api, tokens);

//     final attendance = await repository.attendanceList(date: '2026-12-16');
//     final leaves = await repository.approvedLeaves();

//     expect(attendance.map((row) => row['employee']['id']), [1, 2]);
//     expect(leaves.map((row) => row['id']), [21, 22]);
//     expect(adapter.requests, hasLength(4));
//     expect(adapter.requests[0].uri.path, '/api/v1/attendance/admin/');
//     expect(adapter.requests[0].queryParameters, {
//       'date': '2026-12-16',
//       'page': 1,
//       'page_size': 100,
//     });
//     expect(adapter.requests[1].queryParameters['page'], 2);
//     expect(adapter.requests[2].uri.path, '/api/v1/leaves/approvals/');
//     expect(adapter.requests[2].queryParameters['status'], 'APPROVED');
//     expect(adapter.requests[3].queryParameters['page'], 2);
//   });
// }

// class _DashboardAdapter implements HttpClientAdapter {
//   final requests = <RequestOptions>[];

//   @override
//   Future<ResponseBody> fetch(
//     RequestOptions options,
//     Stream<Uint8List>? requestStream,
//     Future<void>? cancelFuture,
//   ) async {
//     requests.add(options);
//     final page = int.parse('${options.queryParameters['page']}');
//     final isAttendance = options.uri.path == '/api/v1/attendance/admin/';
//     final rowId = page;
//     final result = isAttendance
//         ? {
//             'employee': {'id': rowId},
//             'attendance_date': '2026-12-16',
//             'status': 'PRESENT',
//           }
//         : {
//             'id': 20 + rowId,
//             'employee_code': 'EMP-$rowId',
//             'start_date': '2026-12-16',
//             'end_date': '2026-12-16',
//             'status': 'APPROVED',
//           };
//     final body = {
//       'success': true,
//       'data': {
//         'count': 2,
//         'page': page,
//         'page_size': 100,
//         'results': [result],
//       },
//     };
//     return ResponseBody.fromString(
//       jsonEncode(body),
//       200,
//       headers: {
//         Headers.contentTypeHeader: [Headers.jsonContentType],
//       },
//     );
//   }

//   @override
//   void close({bool force = false}) {}
// }
