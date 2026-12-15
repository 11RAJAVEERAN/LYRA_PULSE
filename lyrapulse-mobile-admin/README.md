1) assets/ folder-a project root-la (pubspec.yaml irukkura idathula) copy pannunga
2) lib/app/modules/auth/ ulla 4 files-a replace pannunga (auth_scaffold.dart puthu file)
3) pubspec.yaml la 'flutter:' keezha idhai add pannunga:
     assets:
       - assets/images/
4) flutter pub get  ->  flutter run
# Approvals module (GetX)

The approvals feature lives in `lib/app/modules/approvals/`.

## 1. pubspec.yaml (illana add pannu)
    get, dio, google_fonts, intl

## 2. Routes
app_routes.dart:
    static const approvals = '/approvals';

app_pages.dart:
    GetPage(
      name: Routes.approvals,
      page: () => const ApprovalsView(),
      binding: ApprovalsBinding(),
    ),

Bottom nav tab-ah use panna: nav binding-la `ApprovalsBinding().dependencies();`
call pannu, tab body-la `const ApprovalsView()` vai.
(View-la bottom nav illa, ungaloda existing nav use aagum.)

## 3. Unga project-ku match panna vendiyadhu
- Binding uses the existing `ApiClient` Dio instance (host-only base URL and JWT interceptor).
- AppColors-la indha names irukkanum: primary, background, surface, textPrimary,
  textSecondary, border, success, warning, error. Per vera-na find/replace pannu.
- Reject API accepts an optional `{"note": "..."}` body, as defined by the backend.

## APIs used
All paths include `/api/v1/` exactly once; the configured base URL contains only the host.

GET  /api/v1/leaves/approvals/          (`status`, `page`, `page_size`, optional `applied_from` and `applied_to`)
POST /api/v1/leaves/approvals/<id>/approve/
POST /api/v1/leaves/approvals/<id>/reject/ (`note` optional)

The GET response uses the `{success, message, data}` envelope, with
`data.count`, `data.page`, `data.page_size`, and `data.results[]`.
