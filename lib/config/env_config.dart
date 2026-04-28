// lib/config/env_config.dart
import 'package:flutter_dotenv/flutter_dotenv.dart';

class EnvConfig {
  static Future<void> load() async {
    await dotenv.load(fileName: ".env");
  }

  static String get onesignalAppId {
    return dotenv.env['ONESIGNAL_APP_ID'] ?? '';
  }

  static String get onesignalApiKey {
    return dotenv.env['ONESIGNAL_API_KEY'] ?? '';
  }

  static String get baseUrl {
    return dotenv.env['BASE_URL'] ?? '';
  }
}
