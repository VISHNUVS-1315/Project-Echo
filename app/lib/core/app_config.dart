import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;

class AppConfig {
  static const String _envBaseUrl = String.fromEnvironment('BASE_URL');

  /// Default URL per platform when BASE_URL is not overridden at build time:
  /// - Android emulator: http://10.0.2.2:8000 (host machine)
  /// - USB Android with `adb reverse tcp:8000 tcp:8000`: pass --dart-define=BASE_URL=http://127.0.0.1:8000
  /// - Web / Desktop: http://127.0.0.1:8000
  static String get defaultBaseUrl => kReleaseMode
      ? 'https://recall-backend-gkfo.onrender.com'
      : (kIsWeb ? 'http://127.0.0.1:8000' : 'http://10.0.2.2:8000');

  static String? _runtimeBaseUrl;
  static String _defaultBrain = 'auto';

  static String get baseUrl {
    if (_runtimeBaseUrl != null && _runtimeBaseUrl!.trim().isNotEmpty) {
      return _runtimeBaseUrl!.trim();
    }
    if (_envBaseUrl.trim().isNotEmpty) {
      return _envBaseUrl.trim();
    }
    return defaultBaseUrl;
  }

  static void configure({required String baseUrl}) {
    final trimmed = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isNotEmpty) {
      _runtimeBaseUrl = trimmed;
    }
  }

  static String get defaultBrain => _defaultBrain;

  static void setDefaultBrain(String brain) {
    if (brain == 'auto' || brain == 'adaption_labs' || brain == 'gemini') {
      _defaultBrain = brain;
    }
  }
}
