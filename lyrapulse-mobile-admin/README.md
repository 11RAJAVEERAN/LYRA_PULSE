# Lyra Pulse Admin – Menu → Employee List → Insights

இந்த ZIP-ல் screenshot flow-க்கு தேவையான GetX module உள்ளது.

## Screens
1. Menu screen – profile, organization, Refer & Earn, Manage menu.
2. All Employees – search, employee cards, status chip, biometric indicator.
3. Insights – month calendar, attendance legend, More Details cards.

## பயன்படுத்திய documented API endpoints
- `GET /api/v1/employees/`
- `GET /api/v1/employees/<int:pk>/`
- `GET /api/v1/attendance/admin/<int:employee_id>/`
- `GET /api/v1/shift-assignments/history/<int:employee_id>/`
- `GET /api/v1/employees/<int:pk>/documents/`

இந்த API list-ல் Salary Slip, Loan & Advance, Arrears, Perk & Penalties, Employee Track ஆகியவற்றுக்கான API route இல்லை. அதனால் அவற்றுக்கு போலியான API call சேர்க்கவில்லை; UI-ல் “API not connected” தகவல் மட்டும் காட்டப்படும்.

## Project-ல் சேர்ப்பது
`lib/features/employee_management/` folder-ஐ உங்கள் Admin project-ன் `lib/features/` உள்ளே copy செய்யவும்.

### Dependencies
`pubspec.yaml`-ல் ஏற்கனவே இல்லாவிட்டால்:
```yaml
dependencies:
  get: ^4.6.6
  dio: ^5.4.0
  google_fonts: ^6.2.1
```
பிறகு `flutter pub get`.

### முக்கிய integration
இந்த module-ல் `EmployeeManagementBinding` ஒரு configured `Dio` instance-ஐ `Get.find<Dio>()` மூலம் பெறுகிறது. உங்கள் app-ல் JWT interceptor உடன் பயன்படுத்தும் அதே Dio instance-ஐ `MainBinding` அல்லது `InitialBinding`-ல் register செய்ய வேண்டும்:
```dart
Get.put<Dio>(yourConfiguredDio, permanent: true);
```
`yourConfiguredDio` என்பது உங்கள் தற்போதைய `ApiClient`/`DioClient` பயன்படுத்தும் authenticated Dio instance ஆக இருக்க வேண்டும். புதிய unauthenticated Dio உருவாக்க வேண்டாம்.

### Routes
உங்கள் `AppRoutes`-ல் சேர்க்கவும்:
```dart
static const employeeMenu = '/employee-menu';
static const employees = '/employees';
static const employeeInsights = '/employee-insights';
```

உங்கள் `AppPages`-ல்:
```dart
GetPage(
  name: AppRoutes.employeeMenu,
  page: () => const EmployeeMenuView(),
  binding: EmployeeManagementBinding(),
),
GetPage(
  name: AppRoutes.employees,
  page: () => const EmployeeListView(),
  binding: EmployeeManagementBinding(),
),
GetPage(
  name: AppRoutes.employeeInsights,
  page: () => const EmployeeInsightsView(),
  binding: EmployeeManagementBinding(),
),
```
Imports:
```dart
import 'features/employee_management/bindings/employee_management_binding.dart';
import 'features/employee_management/views/employee_menu_view.dart';
import 'features/employee_management/views/employee_list_view.dart';
import 'features/employee_management/views/employee_insights_view.dart';
```
உங்கள் project-ல் routes/bindings ஏற்கனவே வேறு naming style-ல் இருந்தால் அதற்கேற்ப import/path மட்டும் மாற்றவும்.

## API response field mapping குறிப்பு
உங்களிடம் share செய்யப்பட்ட API inventory-ல் endpoint/methods இருக்கின்றன; ஆனால் employee list/detail மற்றும் attendance response-ன் முழு JSON field schema இல்லை. எனவே model-ல் பல பொதுவான field aliases மூலம் safe mapping வைத்துள்ளேன். உங்கள் backend response-ல் வேறு field பெயர்கள் இருந்தால் `models/employee_model.dart` மற்றும் `models/attendance_day_model.dart`-ல் மட்டும் map செய்யவும்.

`GET /attendance/admin/<employee_id>/` response-ல் month/day status records வருவது API inventory-ல் உறுதி செய்யப்படவில்லை. Insights calendar-ல் response-ல் கிடைக்கும் date/status list மட்டும் காட்டப்படும்; data format வேறாக இருந்தால் model mapping update தேவை.

## Current scope
- Employee List: GET employees, local search.
- Insights: GET employee detail + admin attendance detail.
- Basic Details: employee detail already fetched; details card opens basic detail dialog.
- Manage Shift: shift assignment history API call.
- Document Library: employee documents API call.
- Remaining cards are visible UI placeholders because corresponding APIs are not in supplied API inventory.
