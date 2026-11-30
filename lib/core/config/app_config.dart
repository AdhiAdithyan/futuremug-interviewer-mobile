import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which backend the app talks to. Chosen at build time:
///
///   flutter run --dart-define=APP_ENV=mock
///
/// `staging` is the default. `mock` answers every request from in-app
/// fixtures, so the app runs without a backend or Firebase files.
enum AppEnvironment { mock, staging, prod }

class AppConfig {
  const AppConfig({
    required this.environment,
    required this.baseUrl,
    this.connectTimeout = const Duration(seconds: 15),
    this.receiveTimeout = const Duration(seconds: 30),
    this.sendTimeout = const Duration(seconds: 30),
    this.mockLatency = const Duration(milliseconds: 500),
  });

  factory AppConfig.fromEnvironment() {
    const envName = String.fromEnvironment('APP_ENV', defaultValue: 'staging');
    const overrideUrl = String.fromEnvironment('API_BASE_URL');
    final environment = AppEnvironment.values.firstWhere(
      (e) => e.name == envName,
      orElse: () => AppEnvironment.staging,
    );
    return AppConfig(
      environment: environment,
      baseUrl:
          overrideUrl.isNotEmpty ? overrideUrl : _defaultBaseUrl(environment),
    );
  }

  final AppEnvironment environment;
  final String baseUrl;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final Duration sendTimeout;

  /// Simulated network delay for the mock API (tests use zero).
  final Duration mockLatency;

  bool get isMock => environment == AppEnvironment.mock;
  bool get isProduction => environment == AppEnvironment.prod;

  // Panel App API v1 (28 Nov 2026). Production URL is not published yet:
  // pass --dart-define=API_BASE_URL=... once futuremug shares it.
  static String _defaultBaseUrl(AppEnvironment env) => switch (env) {
        AppEnvironment.staging => 'https://newdev.futuremug.com/v1/api/panel',
        AppEnvironment.prod => 'https://newdev.futuremug.com/v1/api/panel',
        AppEnvironment.mock => 'https://mock.futuremug.local/v1/api/panel',
      };
}

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);
