import 'package:get/get.dart';

import '../modules/auth/auth_binding.dart';
import '../modules/auth/login_view.dart';
import '../modules/auth/otp_view.dart';
import '../modules/dashboard/dashboard_binding.dart';
import '../modules/dashboard/dashboard_view.dart';
import '../modules/employees/employee_detail_view.dart';
import '../modules/more/simple_list_view.dart';
import '../modules/splash/splash_view.dart';
import 'app_routes.dart';

class AppPages {
  static final pages = <GetPage>[
    GetPage(name: Routes.splash, page: () => const SplashView()),
    GetPage(name: Routes.login, page: () => const LoginView(), binding: AuthBinding()),
    GetPage(name: Routes.otp, page: () => const OtpView(), binding: AuthBinding()),
    GetPage(name: Routes.dashboard, page: () => const DashboardView(), binding: DashboardBinding()),
    GetPage(name: Routes.employeeDetail, page: () => const EmployeeDetailView()),
    GetPage(name: Routes.simpleList, page: () => const SimpleListView()),
  ];
}
