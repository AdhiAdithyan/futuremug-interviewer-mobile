import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/router/app_routes.dart';
import 'package:futuremug_interviewer/core/router/auth_redirect.dart';
import 'package:futuremug_interviewer/core/router/scaffold_with_navbar.dart';
import 'package:futuremug_interviewer/features/app_version/app_version.dart';
import 'package:futuremug_interviewer/features/app_version/force_update_screen.dart';
import 'package:futuremug_interviewer/features/authentication/application/auth_controller.dart';
import 'package:futuremug_interviewer/features/authentication/presentation/login_screen.dart';
import 'package:futuremug_interviewer/features/authentication/presentation/splash_screen.dart';
import 'package:futuremug_interviewer/features/dashboard/presentation/dashboard_screen.dart';
import 'package:futuremug_interviewer/features/interviews/presentation/interview_detail_screen.dart';
import 'package:futuremug_interviewer/features/interviews/presentation/interview_list_screen.dart';
import 'package:futuremug_interviewer/features/notifications/presentation/notifications_screen.dart';
import 'package:futuremug_interviewer/features/profile/presentation/profile_screen.dart';
import 'package:futuremug_interviewer/features/profile/presentation/settings_screen.dart';
import 'package:futuremug_interviewer/features/requests/presentation/request_detail_screen.dart';
import 'package:futuremug_interviewer/features/requests/presentation/request_list_screen.dart';
import 'package:go_router/go_router.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Set by the splash screen once the version check and session read finish.
final startupDoneProvider = StateProvider<bool>((ref) => false);

class _RouterRefresh extends ChangeNotifier {
  void notify() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  ref
    ..listen(authControllerProvider, (_, __) => refresh.notify())
    ..listen(startupDoneProvider, (_, __) => refresh.notify())
    ..listen(appVersionProvider, (_, __) => refresh.notify())
    ..onDispose(refresh.dispose);

  int idOf(GoRouterState state) =>
      int.tryParse(state.pathParameters['id'] ?? '') ?? 0;

  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    debugLogDiagnostics: kDebugMode,
    refreshListenable: refresh,
    redirect: (context, state) => resolveRedirect(
      startupDone: ref.read(startupDoneProvider),
      forceUpdate: ref.read(appVersionProvider)?.forceUpdate ?? false,
      auth: ref.read(authControllerProvider),
      location: state.matchedLocation,
    ),
    routes: [
      GoRoute(path: '/', redirect: (_, __) => AppRoutes.splash),
      GoRoute(path: AppRoutes.splash, builder: (_, __) => const SplashScreen()),
      GoRoute(path: AppRoutes.login, builder: (_, __) => const LoginScreen()),
      GoRoute(
        path: AppRoutes.forceUpdate,
        builder: (_, __) => const ForceUpdateScreen(),
      ),
      // Detail and settings screens use the root navigator: they open full
      // screen above the tab bar and are pushed, so back returns to whatever
      // screen opened them (even from another tab). Opening one with `go`
      // (deep link, push notification) puts its tab's list underneath.
      StatefulShellRoute.indexedStack(
        builder: (_, __, navigationShell) =>
            ScaffoldWithNavBar(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                builder: (_, __) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.requests,
                builder: (_, __) => const RequestListScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) =>
                        RequestDetailScreen(requestId: idOf(state)),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.interviews,
                builder: (_, __) => const InterviewListScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) =>
                        InterviewDetailScreen(interviewId: idOf(state)),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.notifications,
                builder: (_, __) => const NotificationsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (_, __) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'settings',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, __) => const SettingsScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});
