import 'package:flutter_test/flutter_test.dart';
import 'package:futuremug_interviewer/core/router/app_routes.dart';
import 'package:futuremug_interviewer/core/router/auth_redirect.dart';
import 'package:futuremug_interviewer/features/authentication/domain/auth_state.dart';
import 'package:futuremug_interviewer/features/authentication/domain/panel.dart';

const _panel = Panel(
  interviewerId: 1,
  name: 'Anil Kumar',
  nickname: 'Anil',
  email: 'a@b.com',
  whatsapp: null,
  verified: true,
);

String? go(
  String location, {
  bool startup = true,
  bool force = false,
  AuthState auth = const Authenticated(_panel),
}) =>
    resolveRedirect(
      startupDone: startup,
      forceUpdate: force,
      auth: auth,
      location: location,
    );

void main() {
  test('splash until start-up finishes', () {
    expect(go(AppRoutes.dashboard, startup: false), AppRoutes.splash);
    expect(go(AppRoutes.splash, startup: false), isNull);
    expect(go(AppRoutes.dashboard, auth: const AuthUnknown()), AppRoutes.splash);
  });

  test('force update blocks everything', () {
    expect(go(AppRoutes.dashboard, force: true), AppRoutes.forceUpdate);
    expect(go(AppRoutes.login, force: true), AppRoutes.forceUpdate);
    expect(go(AppRoutes.forceUpdate, force: true), isNull);
  });

  test('signed out goes to login', () {
    const out = Unauthenticated();
    expect(go(AppRoutes.requests, auth: out), AppRoutes.login);
    expect(go(AppRoutes.login, auth: out), isNull);
  });

  test('signed in leaves entry routes for the dashboard', () {
    expect(go(AppRoutes.login), AppRoutes.dashboard);
    expect(go(AppRoutes.splash), AppRoutes.dashboard);
    expect(go(AppRoutes.forceUpdate), AppRoutes.dashboard);
    expect(go(AppRoutes.requestDetail(41)), isNull);
  });
}
