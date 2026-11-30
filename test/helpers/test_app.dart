import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futuremug_interviewer/app.dart';
import 'package:futuremug_interviewer/core/config/app_config.dart';

/// Mock API with no artificial delay.
const testConfig = AppConfig(
  environment: AppEnvironment.mock,
  baseUrl: 'https://mock.futuremug.local/v1/api/panel',
  mockLatency: Duration.zero,
);

/// Overrides for a test scope: mock API, in-memory secure storage.
List<Override> testOverrides([List<Override> extra = const []]) {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});
  return [
    ...appRootOverrides(),
    appConfigProvider.overrideWithValue(testConfig),
    ...extra,
  ];
}

ProviderContainer createTestContainer([List<Override> extra = const []]) =>
    ProviderContainer(overrides: testOverrides(extra));
