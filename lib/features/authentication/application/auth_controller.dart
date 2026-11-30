import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:futuremug_interviewer/core/logging/app_logger.dart';
import 'package:futuremug_interviewer/core/push/push_service.dart';
import 'package:futuremug_interviewer/features/authentication/data/auth_repository.dart';
import 'package:futuremug_interviewer/features/authentication/domain/auth_state.dart';
import 'package:futuremug_interviewer/features/authentication/domain/panel.dart';

/// Owns the signed-in session. Screens call [signIn] / [signOut]; the router
/// watches the state and redirects. Methods throw `ApiException`s.
class AuthController extends Notifier<AuthState> {
  Future<void>? _restoring;

  @override
  AuthState build() {
    final restoring = _restore();
    _restoring = restoring;
    unawaited(restoring);
    return const AuthUnknown();
  }

  /// Completes once the stored session has been read at start-up.
  Future<void> get ready => _restoring ?? Future<void>.value();

  AuthRepository get _repository => ref.read(authRepositoryProvider);

  Future<void> _restore() async {
    try {
      final panel = await _repository.restoreSession();
      if (state is! AuthUnknown) return;
      state = panel == null ? const Unauthenticated() : Authenticated(panel);
    } on Object catch (error, stackTrace) {
      AppLogger.error('Session restore failed', error, stackTrace);
      if (state is AuthUnknown) state = const Unauthenticated();
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    await ready;
    final fcmToken = await ref.read(pushServiceProvider).currentToken();
    final panel = await _repository.login(
      email: email.trim(),
      password: password,
      fcmToken: fcmToken,
    );
    state = Authenticated(panel);
  }

  /// Keeps the cached panel current after `/me`.
  void updatePanel(Panel panel) {
    if (state is Authenticated) state = Authenticated(panel);
  }

  Future<void> signOut({String? reason}) async {
    try {
      await _repository.logout();
    } on Object catch (error, stackTrace) {
      AppLogger.error('Sign-out cleanup failed', error, stackTrace);
      await _repository.clearLocalSession();
    }
    state = Unauthenticated(reason: reason);
  }

  /// Revoked, signed out elsewhere, disabled, or refresh failed.
  void onSessionEnded() {
    if (state is! Authenticated) return;
    unawaited(() async {
      await _repository.clearLocalSession();
      state = const Unauthenticated(
        reason: 'Your session has ended. Please sign in again.',
      );
    }());
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// `GET /me`: profile, counts and push status. Invalidate to refresh.
final meProvider = FutureProvider<MeSummary>((ref) async {
  final summary = await ref.watch(authRepositoryProvider).me();
  ref.read(authControllerProvider.notifier).updatePanel(summary.panel);
  return summary;
});
