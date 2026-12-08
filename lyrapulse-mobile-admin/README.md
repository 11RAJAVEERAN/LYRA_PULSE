# Lyra Admin (Flutter + GetX)

## Run panna
1. `flutter create .`   (android/ios folders generate aagum; lib/ & pubspec.yaml overwrite aagadhu)
2. `flutter pub get`
3. lib/app/core/constants/api_endpoints.dart -> baseUrl maathunga
4. `flutter run`

## Backend-oda match panna maathanum idangal
- admin_repository.dart -> sendOtp / verifyOtp body keys (phone/otp), token keys (access/refresh)
- helpers.dart `pick([...])` keys -> response field names
- home_tab.dart -> summary response keys
