import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/app.dart';
import 'package:futuremug_interviewer/core/config/app_config.dart';
import 'package:futuremug_interviewer/core/config/device_identity.dart';
import 'package:futuremug_interviewer/core/logging/app_logger.dart';
import 'package:futuremug_interviewer/core/push/push_service.dart';
import 'package:futuremug_interviewer/core/security/secure_storage_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLogger.error('Flutter error', details.exception, details.stack);
  };
  WidgetsBinding.instance.platformDispatcher.onError = (error, stackTrace) {
    AppLogger.error('Uncaught error', error, stackTrace);
    return true;
  };

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  final config = AppConfig.fromEnvironment();
  final firebaseReady = await initFirebase(isMock: config.isMock);
  final storage = SecureStorageService(
    const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
    ),
  );
  final device = await loadDeviceIdentity(storage);

  runApp(
    ProviderScope(
      overrides: [
        ...appRootOverrides(),
        appConfigProvider.overrideWithValue(config),
        deviceIdentityProvider.overrideWithValue(device),
        firebaseReadyProvider.overrideWithValue(firebaseReady),
      ],
      observers: const [_ProviderErrorLogger()],
      child: const FuturemugPanelApp(),
    ),
  );
}

/// Logs providers that fail.
class _ProviderErrorLogger extends ProviderObserver {
  const _ProviderErrorLogger();

  @override
  void providerDidFail(
    ProviderBase<Object?> provider,
    Object error,
    StackTrace stackTrace,
    ProviderContainer container,
  ) {
    AppLogger.error(
      'Provider ${provider.name ?? provider.runtimeType} failed',
      error,
      stackTrace,
    );
  }
}
