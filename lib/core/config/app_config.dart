import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which backend the app talks to. Chosen at build time by the Android or
/// iOS flavor (`--flavor qa` is staging, `--flavor live` is prod), or explicitly:
///
///   flutter run --flavor qa --dart-define=APP_ENV=mock
///
/// `APP_ENV` wins over the flavor. `mock` answers every request from in-app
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
    const explicitEnv = String.fromEnvironment('APP_ENV');
    const overrideUrl = String.fromEnvironment('API_BASE_URL');
    final envName = explicitEnv.isNotEmpty
        ? explicitEnv
        : environmentForFlavor(appFlavor).name;
    final environment = AppEnvironment.values.firstWhere(
      (e) => e.name == envName,
      orElse: () => AppEnvironment.staging,
    );
    return AppConfig(
      environment: environment,
      baseUrl: overrideUrl.isNotEmpty
          ? overrideUrl
          : _defaultBaseUrl(environment),
    );
  }

  /// The backend for a build flavor: `qa` talks to staging, `live` to
  /// production. No flavor (or an unknown one) means staging.
  static AppEnvironment environmentForFlavor(String? flavor) =>
      switch (flavor) {
        'live' => AppEnvironment.prod,
        _ => AppEnvironment.staging,
      };

  final AppEnvironment environment;
  final String baseUrl;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final Duration sendTimeout;

  /// Simulated network delay for the mock API (tests use zero).
  final Duration mockLatency;

  bool get isMock => environment == AppEnvironment.mock;
  bool get isProduction => environment == AppEnvironment.prod;

  /// Every build before 1.0.2, prod included, talked to this server.
  static const stagingBaseUrl = 'https://newdev.futuremug.com/v1/api/panel';

  // Panel App API v1 (28 Nov 2026).
  static String _defaultBaseUrl(AppEnvironment env) => switch (env) {
    AppEnvironment.staging => stagingBaseUrl,
    AppEnvironment.prod => 'https://futuremug.co.in/v1/api/panel',
    AppEnvironment.mock => 'https://mock.futuremug.local/v1/api/panel',
  };
}

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);
