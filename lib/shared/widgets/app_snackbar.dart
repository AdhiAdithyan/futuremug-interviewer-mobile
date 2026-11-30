import 'package:flutter/material.dart';
import 'package:futuremug_interviewer/core/network/api_exception.dart';

/// One place to show feedback, so every screen looks and behaves the same.
abstract final class AppSnackbar {
  static void showError(BuildContext context, String message) {
    _show(context, message, isError: true);
  }

  /// The panel-facing message of an API error, or a generic one.
  static String messageOf(Object error) => error is ApiException
      ? error.message
      : 'Something went wrong. Please try again.';

  static void showInfo(BuildContext context, String message) {
    _show(context, message, isError: false);
  }

  static void _show(
    BuildContext context,
    String message, {
    required bool isError,
  }) {
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? scheme.error : null,
        ),
      );
  }
}
