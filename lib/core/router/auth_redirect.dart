import 'package:futuremug_interviewer/core/router/app_routes.dart';
import 'package:futuremug_interviewer/features/authentication/domain/auth_state.dart';

/// Decides where a navigation to [location] should go, or `null` to allow
/// it. Pure so every rule is unit-tested.
///
/// 1. Until start-up (version check + session read) finishes: splash.
/// 2. `force_update`: only the update screen.
/// 3. Signed out: only login.
/// 4. Signed in: never splash, login or update.
String? resolveRedirect({
  required bool startupDone,
  required bool forceUpdate,
  required AuthState auth,
  required String location,
}) {
  final path = Uri.parse(location).path;

  if (!startupDone || auth is AuthUnknown) {
    return path == AppRoutes.splash ? null : AppRoutes.splash;
  }
  if (forceUpdate) {
    return path == AppRoutes.forceUpdate ? null : AppRoutes.forceUpdate;
  }
  if (auth is Unauthenticated) {
    return path == AppRoutes.login ? null : AppRoutes.login;
  }
  const entry = {AppRoutes.splash, AppRoutes.login, AppRoutes.forceUpdate, '/'};
  return entry.contains(path) ? AppRoutes.dashboard : null;
}
