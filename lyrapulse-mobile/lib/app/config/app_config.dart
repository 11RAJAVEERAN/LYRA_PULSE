abstract final class AppConfig {
  static const String appName = 'Lyra Pulse';
  static const String companyName = 'LyraTech';
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://cz3hhsxq-8001.inc1.devtunnels.ms/api/v1/',
  );
}

// abstract final class AppConfig {
//   static const String appName = 'Lyra Pulse';
//   static const String companyName = 'LyraTech';

//   static const String apiBaseUrl = String.fromEnvironment(
//     'API_BASE_URL',
//     defaultValue: 'http://192.168.1.100:8000/api/v1/',
//   );
// }

// abstract final class AppConfig {
//   static const String appName = 'Lyra Pulse';
//   static const String companyName = 'LyraTech';
//   static const String apiBaseUrl = String.fromEnvironment(
//     'API_BASE_URL',
//     defaultValue: 'https://4vflz9vf-8000.inc1.devtunnels.ms/',
//   );
// }
