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
import 'app_routes.dart';

class AppPages {
  static final pages = <GetPage>[
    GetPage(name: Routes.splash, page: () => const SplashView(), binding: SplashBinding()),
    GetPage(name: Routes.login, page: () => const LoginView(), binding: AuthBinding()),
    GetPage(name: Routes.otp, page: () => const OtpView(), binding: AuthBinding()),
    GetPage(name: Routes.main, page: () => const MainView(), binding: MainBinding()),
    GetPage(name: Routes.employeeDetail, page: () => const EmployeeDetailView(), binding: EmployeeDetailBinding()),
    GetPage(name: Routes.branches, page: () => const BranchesView(), binding: BranchesBinding()),
    GetPage(name: Routes.shifts, page: () => const ShiftsView(), binding: ShiftsBinding()),
    GetPage(name: Routes.departments, page: () => const DepartmentsView(), binding: DepartmentsBinding()),
    GetPage(name: Routes.designations, page: () => const DesignationsView(), binding: DesignationsBinding()),
    GetPage(name: Routes.approvals, page: () => const ApprovalsView(), binding: ApprovalsBinding())

  ];
}
