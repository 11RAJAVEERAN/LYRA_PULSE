// import 'package:dio/dio.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_test/flutter_test.dart';
// import 'package:get/get.dart';
// import 'package:lyra_admin/app/routes/app_pages.dart';
// import 'package:lyra_admin/app/modules/employee_management/employee_management_routes.dart';
// import 'package:lyra_admin/app/modules/employee_management/services/employee_management_api.dart';

// void main() {
//   setUp(() {
//     Get.testMode = true;
//     Get.put<EmployeeManagementApi>(_EmployeeManagementApiFake());
//   });

//   tearDown(Get.reset);

//   testWidgets('Add button opens the Add Employee page', (tester) async {
//     await tester.pumpWidget(
//       GetMaterialApp(
//         initialRoute: EmployeeManagementRoutes.employees,
//         getPages: AppPages.pages,
//       ),
//     );
//     await tester.pumpAndSettle();

//     await tester.tap(find.widgetWithText(ElevatedButton, 'Add'));
//     await tester.pumpAndSettle();

//     expect(find.text('Add Employee'), findsOneWidget);
//   });
// }

// class _EmployeeManagementApiFake extends EmployeeManagementApi {
//   _EmployeeManagementApiFake() : super(Dio());

//   @override
//   Future<dynamic> getEmployees() async => {'data': []};

//   @override
//   Future<dynamic> getEmployeeFormAccess() async => {
//         'data': {
//           'can_view_sensitive': false,
//           'can_change_sensitive': false,
//           'can_edit_attendance_permissions': false,
//         },
//       };

//   @override
//   Future<dynamic> getBranches({bool includeInactive = false}) async =>
//       {'data': []};

//   @override
//   Future<dynamic> getDepartments({bool includeInactive = false}) async =>
//       {'data': []};

//   @override
//   Future<dynamic> getDesignations({bool includeInactive = false}) async =>
//       {'data': []};

//   @override
//   Future<dynamic> getEmployeeTypes({bool includeInactive = false}) async =>
//       {'data': []};

//   @override
//   Future<dynamic> getPayrollGroups({bool includeInactive = false}) async =>
//       {'data': []};
// }
