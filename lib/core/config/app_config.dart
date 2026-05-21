import 'package:flutter/foundation.dart';

class AppConfig {
  static String get apiBaseUrl {
    const overridden = String.fromEnvironment('API_BASE_URL');
    if (overridden.isNotEmpty) return overridden;

    if (kIsWeb) return 'http://localhost:3000/api';

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'http://10.0.2.2:3000/api';
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
      case TargetPlatform.fuchsia:
        return 'http://localhost:3000/api';
    }
  }

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get supabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static String get magicLinkRedirect {
    const overridden = String.fromEnvironment('MAGIC_LINK_REDIRECT');
    if (overridden.isNotEmpty) return overridden;
    return 'io.fitagent.app://login-callback';
  }
}
