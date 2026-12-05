class AppConfig {
  // Backend API base URL
  // For Android emulator: http://10.0.2.2:8000
  // For USB phone with adb reverse: http://10.0.2.2:8000 or http://localhost:8000
  // For web deployment: configure via --dart-define
  static const String defaultBaseUrl = 'http://10.0.2.2:8000';

  /// Base URL configured via --dart-define during build
  static String get baseUrl => _baseUrl ?? defaultBaseUrl;

  static String? _baseUrl;

  /// Configure base URL from build flags
  static void configure({required String baseUrl}) {
    _baseUrl = baseUrl;
  }
}