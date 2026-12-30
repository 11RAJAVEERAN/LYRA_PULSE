// import 'package:dio/dio.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_test/flutter_test.dart';
// import 'package:get/get.dart';
// import 'package:lyra_admin/app/modules/employee_management/controllers/employee_profile_controller.dart';
// import 'package:lyra_admin/app/modules/employee_management/services/employee_management_api.dart';
// import 'package:lyra_admin/app/modules/employee_management/views/employee_profile_tabs.dart';
// import 'package:lyra_admin/app/modules/employee_management/views/employee_profile_view.dart';

// void main() {
//   TestWidgetsFlutterBinding.ensureInitialized();

//   setUp(() {
//     Get.testMode = true;
//   });

//   tearDown(Get.reset);

//   test('loads only the selected employee ID', () async {
//     final api = _EmployeeProfileApiFake()..employeeIdToReturn = 84;
//     final controller = EmployeeProfileController(api, employeeId: 42);

//     await controller.loadProfile();

//     expect(api.requestedEmployeeIds, [42]);
//     expect(controller.profile.value, isNull);
//     expect(controller.errorMessage.value, contains('did not match'));
//     controller.onClose();
//   });

//   testWidgets('renders backend identity and hides inaccessible sensitive data',
//       (tester) async {
//     final api = _EmployeeProfileApiFake()..canViewSensitive = false;
//     final controller = EmployeeProfileController(api, employeeId: 42);
//     Get.put<EmployeeProfileController>(controller);

//     await tester.pumpWidget(
//       const GetMaterialApp(home: EmployeeProfileView()),
//     );
//     await tester.pumpAndSettle();

//     expect(find.text('Ada Lovelace'), findsNWidgets(2));
//     expect(find.text('Administrator · Employee ID: 42'), findsOneWidget);
//     expect(find.text('Active'), findsOneWidget);
//     expect(find.text('L1 Approval'), findsNothing);

//     await tester.ensureVisible(find.text('Salary Details'));
//     await tester.tap(find.text('Salary Details'));
//     await tester.pumpAndSettle();
//     expect(find.text('Date of Joining'), findsOneWidget);
//     expect(find.text('Monthly Salary'), findsNothing);

//     await tester.ensureVisible(find.text('Bank Details'));
//     await tester.tap(find.text('Bank Details'));
//     await tester.pumpAndSettle();
//     expect(
//       find.text('Sensitive details are not available for this account.'),
//       findsOneWidget,
//     );
//     expect(find.text('Bank Name'), findsNothing);
//   });

//   testWidgets(
//       'PATCHes changed supported fields and reloads the selected profile',
//       (tester) async {
//     await tester.pumpWidget(
//       const GetMaterialApp(
//         home: Scaffold(body: SizedBox.shrink()),
//       ),
//     );
//     final api = _EmployeeProfileApiFake();
//     final controller = EmployeeProfileController(api, employeeId: 42);

//     await controller.loadProfile();
//     controller.beginEditing();
//     controller.onTextChanged('display_name', 'Ada L.');
//     await controller.saveProfile();

//     expect(api.patchEmployeeId, 42);
//     expect(api.patchBody, {'display_name': 'Ada L.'});
//     expect(api.createCalls, 0);
//     expect(api.requestedEmployeeIds, [42, 42]);
//     expect(controller.profile.value?.data['display_name'], 'Ada L.');
//     expect(controller.isEditing.value, isFalse);
//     Get.closeAllSnackbars();
//     await tester.pumpAndSettle();
//     controller.onClose();
//   });

//   testWidgets('selects, retains, PATCHes, and reloads the backend gender',
//       (tester) async {
//     final api = _EmployeeProfileApiFake();
//     final controller = EmployeeProfileController(api, employeeId: 42);
//     Get.put<EmployeeProfileController>(controller);

//     await tester.pumpWidget(
//       const GetMaterialApp(
//         home: Scaffold(body: EmployeeProfileTabs()),
//       ),
//     );
//     await tester.pumpAndSettle();
//     controller.beginEditing();
//     await tester.pumpAndSettle();

//     await tester.tap(find.byKey(const ValueKey('gender-dropdown')));
//     await tester.pumpAndSettle();
//     await tester.tap(find.text('Male').last);
//     await tester.pumpAndSettle();

//     expect(controller.editValues['gender'], 'MALE');
//     expect(find.text('Male'), findsOneWidget);

//     final contactTab = find.text('Contact Details').first;
//     await tester.ensureVisible(contactTab);
//     await tester.tap(contactTab);
//     await tester.pumpAndSettle();
//     final basicTab = find.text('Basic Details').first;
//     await tester.ensureVisible(basicTab);
//     await tester.tap(basicTab);
//     await tester.pumpAndSettle();
//     expect(controller.editValues['gender'], 'MALE');
//     expect(find.text('Male'), findsOneWidget);

//     await controller.saveProfile();
//     await tester.pumpAndSettle();
//     expect(api.patchBody?['gender'], 'MALE');
//     expect(api.requestedEmployeeIds, [42, 42]);
//     expect(controller.profile.value?.data['gender'], 'MALE');

//     controller.beginEditing();
//     await tester.pumpAndSettle();
//     expect(controller.editValues['gender'], 'MALE');
//     expect(find.text('Male'), findsOneWidget);

//     Get.closeAllSnackbars();
//     await tester.pumpAndSettle();
//     controller.onClose();
//   });
// }

// class _EmployeeProfileApiFake extends EmployeeManagementApi {
//   _EmployeeProfileApiFake() : super(Dio());

//   int employeeIdToReturn = 42;
//   final requestedEmployeeIds = <int>[];
//   int? patchEmployeeId;
//   Map<String, dynamic>? patchBody;
//   int createCalls = 0;
//   bool canViewSensitive = true;
//   bool canChangeSensitive = true;
//   final employee = <String, dynamic>{
//     'id': 42,
//     'employee_code': 'EMP-42',
//     'first_name': 'Ada',
//     'last_name': 'Lovelace',
//     'name': 'Ada Lovelace',
//     'phone_number': '9876543210',
//     'email': 'ada@example.test',
//     'branch': 5,
//     'department': 7,
//     'designation': 8,
//     'display_name': 'Ada',
//     'gender': 'FEMALE',
//     'date_of_birth': '1990-01-01',
//     'address': 'Chennai',
//     'emergency_contact_number': '',
//     'emergency_contact_name': '',
//     'emergency_contact_relation': '',
//     'is_active': true,
//     'employee_type': 1,
//     'door_lock_permission': true,
//     'joining_date': '2020-01-01',
//     'salary_type': 'MONTHLY',
//     'monthly_salary': '1000.00',
//     'payroll_group': 2,
//     'bank_name': 'Bank',
//     'bank_branch_name': 'Main',
//     'bank_account_number_masked': 'XXXX1234',
//     'bank_ifsc_code': 'SBIN0001234',
//   };

//   @override
//   Future<dynamic> getEmployee(int employeeId) async {
//     requestedEmployeeIds.add(employeeId);
//     final result = Map<String, dynamic>.from(employee)
//       ..['id'] = employeeIdToReturn;
//     return {'data': result};
//   }

//   @override
//   Future<dynamic> getEmployeeFormAccess() async => {
//         'data': {
//           'can_view_sensitive': canViewSensitive,
//           'can_change_sensitive': canChangeSensitive,
//           'can_edit_attendance_permissions': true,
//         },
//       };

//   @override
//   Future<dynamic> getBranches({bool includeInactive = false}) async => {
//         'data': [
//           {'id': 5, 'name': 'Main Branch', 'is_active': true},
//         ],
//       };

//   @override
//   Future<dynamic> getDepartments({bool includeInactive = false}) async => {
//         'data': [
//           {
//             'id': 7,
//             'name': 'Operations',
//             'branch': 5,
//             'is_active': true,
//           },
//         ],
//       };

//   @override
//   Future<dynamic> getDesignations({bool includeInactive = false}) async => {
//         'data': [
//           {
//             'id': 8,
//             'name': 'Administrator',
//             'department': 7,
//             'is_active': true,
//           },
//         ],
//       };

//   @override
//   Future<dynamic> getEmployeeTypes({bool includeInactive = false}) async => {
//         'data': [
//           {'id': 1, 'name': 'Permanent', 'is_active': true},
//         ],
//       };

//   @override
//   Future<dynamic> getPayrollGroups({bool includeInactive = false}) async => {
//         'data': [
//           {'id': 2, 'name': 'Monthly', 'is_active': true},
//         ],
//       };

//   @override
//   Future<dynamic> updateEmployee(
//     int employeeId,
//     Map<String, dynamic> body,
//   ) async {
//     patchEmployeeId = employeeId;
//     patchBody = Map<String, dynamic>.from(body);
//     employee.addAll(body);
//     if (body.containsKey('display_name')) {
//       employee['display_name'] = body['display_name'];
//     }
//     return {'data': Map<String, dynamic>.from(employee)};
//   }

//   @override
//   Future<dynamic> createEmployee(Map<String, dynamic> body) async {
//     createCalls++;
//     return {'data': <String, dynamic>{}};
//   }
// }
