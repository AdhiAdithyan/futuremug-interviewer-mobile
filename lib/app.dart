import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/config/app_config.dart';
import 'package:futuremug_interviewer/core/logging/app_logger.dart';
import 'package:futuremug_interviewer/core/network/api_client.dart';
import 'package:futuremug_interviewer/core/push/push_service.dart';
import 'package:futuremug_interviewer/core/router/app_router.dart';
import 'package:futuremug_interviewer/core/router/app_routes.dart';
import 'package:futuremug_interviewer/core/theme/app_theme.dart';
import 'package:futuremug_interviewer/features/authentication/application/auth_controller.dart';
import 'package:futuremug_interviewer/features/authentication/data/auth_repository.dart';
import 'package:futuremug_interviewer/features/authentication/domain/auth_state.dart';
import 'package:futuremug_interviewer/features/interviews/application/interviews_controller.dart';
import 'package:futuremug_interviewer/features/notifications/application/notifications_controller.dart';
import 'package:futuremug_interviewer/features/notifications/domain/app_notification.dart';
import 'package:futuremug_interviewer/features/requests/application/requests_controller.dart';

/// Overrides every root `ProviderScope` needs (the app and tests).
List<Override> appRootOverrides() => [
  // A revoked session or failed refresh signs the panel out.
  sessionEndedCallbackProvider.overrideWith(
    (ref) =>
        () => ref.read(authControllerProvider.notifier).onSessionEnded(),
  ),
];

class FuturemugPanelApp extends ConsumerStatefulWidget {
  const FuturemugPanelApp({super.key});

  @override
  ConsumerState<FuturemugPanelApp> createState() => _FuturemugPanelAppState();
}

class _FuturemugPanelAppState extends ConsumerState<FuturemugPanelApp>
    with WidgetsBindingObserver {
  StreamSubscription<PushEvent>? _pushSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final push = ref.read(pushServiceProvider);
    push.onTokenRefresh = _onTokenRefresh;
    _pushSub = push.events.listen(_onPush);
    unawaited(push.start());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pushSub?.cancel();
    super.dispose();
  }

  bool get _signedIn => ref.read(authControllerProvider) is Authenticated;

  /// Refresh requests and the inbox when the app returns to the foreground.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _signedIn) _refreshFeeds();
  }

  void _refreshFeeds() {
    ref.invalidate(requestsControllerProvider);
    ref.invalidate(notificationsControllerProvider);
    ref.invalidate(meProvider);
  }

  Future<void> _onTokenRefresh(String token) async {
    if (!_signedIn) return;
    final repo = ref.read(authRepositoryProvider);
    if (await repo.pushOptedOut()) return;
    try {
      await repo.registerPushToken(token);
      ref.invalidate(meProvider);
    } on Object catch (error) {
      AppLogger.warning('Push token update failed: $error');
    }
  }

  /// Sends this device's FCM token after sign-in or session restore.
  /// Firebase only reports a token through onTokenRefresh when it changes,
  /// so without this a restored session (or a login made before the token
  /// was ready) leaves the server with push off for this device.
  Future<void> _syncPushToken() async {
    if (await ref.read(authRepositoryProvider).pushOptedOut()) return;
    final token = await ref.read(pushServiceProvider).currentToken();
    if (token != null) await _onTokenRefresh(token);
  }

  void _onPush(PushEvent event) {
    if (!_signedIn) return;
    switch (event.type) {
      case NotificationType.requestClosed:
        final id = event.requestId;
        if (id != null) {
          ref.read(requestsControllerProvider.notifier).remove(id);
          ref.invalidate(requestDetailProvider(id));
          unawaited(ref.read(pushServiceProvider).dismissForRequest(id));
        }
        return;
      case NotificationType.newRequest:
      case NotificationType.requestUpdated:
        ref.invalidate(requestsControllerProvider);
      case NotificationType.confirmAttendance:
        refreshAllInterviews(ref.invalidate);
      case NotificationType.unknown:
        break;
    }
    ref.invalidate(notificationsControllerProvider);
    ref.invalidate(meProvider);

    if (!event.opened) return;
    final router = ref.read(appRouterProvider);
    switch (event.type) {
      case NotificationType.newRequest:
      case NotificationType.requestUpdated:
        final id = event.requestId;
        router.go(
          id == null ? AppRoutes.requests : AppRoutes.requestDetail(id),
        );
      case NotificationType.confirmAttendance:
        final id = event.interviewId;
        router.go(
          id == null ? AppRoutes.interviews : AppRoutes.interviewDetail(id),
        );
      case NotificationType.requestClosed:
      case NotificationType.unknown:
        router.go(AppRoutes.notifications);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Drop cached data when the panel signs out.
    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      if (previous is! Authenticated && next is Authenticated) {
        unawaited(_syncPushToken());
      }
      if (previous is Authenticated && next is Unauthenticated) {
        ref.invalidate(requestsControllerProvider);
        ref.invalidate(notificationsControllerProvider);
        ref.invalidate(meProvider);
        refreshAllInterviews(ref.invalidate);
        ref.read(requestQueryProvider.notifier).state = const RequestQuery();
      }
    });

    final router = ref.watch(appRouterProvider);
    final config = ref.watch(appConfigProvider);

    return MaterialApp.router(
      title: 'Futuremug Panel',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      routerConfig: router,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final content = MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(
              minScaleFactor: 0.85,
              maxScaleFactor: 2.0,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
        if (!config.isMock) return content;
        return Banner(
          message: 'MOCK',
          location: BannerLocation.topEnd,
          child: content,
        );
      },
    );
  }
}
