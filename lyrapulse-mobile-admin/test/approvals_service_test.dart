// import 'dart:convert';
// import 'dart:typed_data';

// import 'package:dio/dio.dart';
// import 'package:flutter_test/flutter_test.dart';

// import 'package:lyra_admin/app/modules/approvals/models/approval_item_model.dart';
// import 'package:lyra_admin/app/modules/approvals/services/approvals_service.dart';

// void main() {
//   group('ApprovalsService', () {
//     test('fetches the backend envelope and follows pagination', () async {
//       final adapter = _ApprovalsAdapter({
//         1: _page(
//             1,
//             [
//               _leave(17, 'PENDING'),
//             ],
//             count: 2,
//             pageSize: 1),
//         2: _page(
//             2,
//             [
//               _leave(18, 'PENDING'),
//             ],
//             count: 2,
//             pageSize: 1),
//       });
//       final service = ApprovalsService(_dio(adapter));

//       final items = await service.fetchLeaveApprovals(
//         status: ApprovalStatus.pending,
//         start: DateTime(2026, 1, 2),
//         end: DateTime(2026, 1, 9),
//       );

//       expect(items.map((item) => item.id), [17, 18]);
//       expect(items.first.employeeName, 'Sample Employee');
//       expect(items.first.employeeCode, 'EMP-17');
//       expect(items.first.title, 'ANNUAL');
//       expect(items.first.days, 2);
//       expect(items.first.reason, 'Personal leave');
//       expect(items.first.status, ApprovalStatus.pending);
//       expect(items.first.submittedOnLabel, '1 Jan 2026');
//       expect(adapter.requests, hasLength(2));
//       for (final request in adapter.requests) {
//         expect(request.uri.path, '/api/v1/leaves/approvals/');
//         expect(request.uri.path.split('/api/v1/'), hasLength(2));
//         expect(request.queryParameters['status'], 'PENDING');
//         expect(request.queryParameters['applied_from'], '2026-01-02');
//         expect(request.queryParameters['applied_to'], '2026-01-09');
//       }
//     });

//     test('reject sends the backend optional note field', () async {
//       final adapter = _ApprovalsAdapter({});
//       final service = ApprovalsService(_dio(adapter));

//       await service.rejectLeave(42, 'Schedule conflict');

//       final request = adapter.requests.single;
//       expect(request.uri.path, '/api/v1/leaves/approvals/42/reject/');
//       expect(request.method, 'POST');
//       expect(request.data, {'note': 'Schedule conflict'});
//     });

//     test('approve posts to the endpoint using the leave request ID', () async {
//       final adapter = _ApprovalsAdapter({});
//       final service = ApprovalsService(_dio(adapter));

//       await service.approveLeave(31);

//       expect(adapter.requests.single.uri.path,
//           '/api/v1/leaves/approvals/31/approve/');
//       expect(adapter.requests.single.method, 'POST');
//     });

//     test('reports an unexpected response instead of returning an empty list',
//         () async {
//       final adapter = _ApprovalsAdapter({
//         1: {'success': true, 'data': []}
//       });
//       final service = ApprovalsService(_dio(adapter));

//       await expectLater(
//         service.fetchLeaveApprovals(status: ApprovalStatus.pending),
//         throwsA(isA<ApprovalsException>()),
//       );
//     });
//   });
// }

// Dio _dio(_ApprovalsAdapter adapter) {
//   return Dio(BaseOptions(baseUrl: 'https://test.example'))
//     ..httpClientAdapter = adapter;
// }

// Map<String, dynamic> _page(
//   int page,
//   List<Map<String, dynamic>> results, {
//   required int count,
//   required int pageSize,
// }) {
//   return {
//     'success': true,
//     'message': 'Success',
//     'data': {
//       'count': count,
//       'page': page,
//       'page_size': pageSize,
//       'results': results,
//     },
//   };
// }

// Map<String, dynamic> _leave(int id, String status) {
//   return {
//     'id': id,
//     'employee_name': 'Sample Employee',
//     'employee_code': 'EMP-$id',
//     'leave_type': 'ANNUAL',
//     'start_date': '2026-02-01',
//     'end_date': '2026-02-02',
//     'total_days': '2.0',
//     'reason': 'Personal leave',
//     'status': status,
//     'applied_at': '2026-01-01T10:00:00Z',
//   };
// }

// class _ApprovalsAdapter implements HttpClientAdapter {
//   _ApprovalsAdapter(this.pages);

//   final Map<int, dynamic> pages;
//   final requests = <RequestOptions>[];

//   @override
//   Future<ResponseBody> fetch(
//     RequestOptions options,
//     Stream<Uint8List>? requestStream,
//     Future<void>? cancelFuture,
//   ) async {
//     requests.add(options);
//     final page = int.tryParse('${options.queryParameters['page']}') ?? 1;
//     final body = options.method == 'POST'
//         ? {'success': true, 'message': 'Success', 'data': {}}
//         : pages[page];
//     return ResponseBody.fromString(
//       jsonEncode(body),
//       200,
//       headers: {
//         Headers.contentTypeHeader: [Headers.jsonContentType]
//       },
//     );
//   }

//   @override
//   void close({bool force = false}) {}
// }
