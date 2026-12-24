import 'package:get/get.dart';

import '../modules/auth/auth_binding.dart';
import '../modules/auth/login_view.dart';
import '../modules/auth/otp_view.dart';
import '../modules/branches/branches_binding.dart';
import '../modules/branches/branches_view.dart';
import '../modules/departments/departments_binding.dart';
import '../modules/departments/departments_view.dart';
import '../modules/designations/designations_binding.dart';
import '../modules/designations/designations_view.dart';
import '../modules/employees/employee_detail_binding.dart';
import '../modules/employees/employee_detail_view.dart';
import '../modules/main/main_binding.dart';
import '../modules/main/main_view.dart';
import '../modules/shifts/shifts_binding.dart';
import '../modules/shifts/shifts_view.dart';
import '../modules/splash/splash_binding.dart';
import '../modules/splash/splash_view.dart';
import '../modules/approvals/approvals_binding.dart';
import '../modules/approvals/approvals_view.dart';
import '../modules/employee_management/employee_management_routes.dart';
import '../modules/employee_management/bindings/employee_management_binding.dart';
import '../modules/employee_management/views/employee_insights_view.dart';
import '../modules/employee_management/views/employee_list_view.dart';
import '../modules/employee_management/views/employee_menu_view.dart';
import '../modules/employee_management/views/regularization_view.dart';
import '../modules/employee_management/views/add_employee_view.dart';
import '../modules/employee_management/views/employee_profile_view.dart';


import 'app_routes.dart';



class AppPages {
  static final pages = <GetPage>[
    GetPage(
        name: Routes.splash,
        page: () => const SplashView(),
        binding: SplashBinding()),
    GetPage(
        name: Routes.login,
        page: () => const LoginView(),
        binding: AuthBinding()),
    GetPage(
        name: Routes.otp, page: () => const OtpView(), binding: AuthBinding()),
    GetPage(
        name: Routes.main,
        page: () => const MainView(),
        binding: MainBinding()),
    GetPage(
        name: Routes.employeeDetail,
        page: () => const EmployeeDetailView(),
        binding: EmployeeDetailBinding()),
    GetPage(
        name: Routes.branches,
        page: () => const BranchesView(),
        binding: BranchesBinding()),
    GetPage(
        name: Routes.shifts,
        page: () => const ShiftsView(),
        binding: ShiftsBinding()),
    GetPage(
        name: Routes.departments,
        page: () => const DepartmentsView(),
        binding: DepartmentsBinding()),
    GetPage(
        name: Routes.designations,
        page: () => const DesignationsView(),
        binding: DesignationsBinding()),
    GetPage(
        name: Routes.approvals,
        page: () => const ApprovalsView(),
        binding: ApprovalsBinding()),
    GetPage(
      name: EmployeeManagementRoutes.menu,
      page: () => const EmployeeMenuView(),
      binding: EmployeeManagementBinding(),
    ),
    GetPage(
      name: EmployeeManagementRoutes.employees,
      page: () => const EmployeeListView(),
      binding: EmployeeManagementBinding(),
    ),
    GetPage(
      name: EmployeeManagementRoutes.insights,
      page: () => const EmployeeInsightsView(),
      binding: EmployeeManagementBinding(),
    ),
    GetPage(
  name: EmployeeManagementRoutes.employeeProfile,
  page: () => const EmployeeProfileView(),
  binding: EmployeeManagementBinding(),
),
    GetPage(
      name: EmployeeManagementRoutes.regularization,
      page: () => const RegularizationView(),
      binding: EmployeeManagementBinding(),
    ),
    GetPage(
      name: EmployeeManagementRoutes.addEmployee,
      page: () => const AddEmployeeView(),
      binding: EmployeeManagementBinding(),
    ),

    
  ];
}
