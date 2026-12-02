import 'package:dio/dio.dart';

/// Every failed API call surfaces as one of these. The backend writes
/// `error.message` for panels, so screens show [message] as it is.
/// Branch on [code] (e.g. `already_taken`, `slot_clash`) where needed.
sealed class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;

  /// `error.code` from the envelope (API v1 §01), if any.
  final String? code;

  @override
  String toString() => '$runtimeType($statusCode, $code): $message';

  /// `401 token_expired`: refresh the access token and retry.
  bool get isTokenExpired => code == 'token_expired';

  /// The session is over; clear tokens and show the login screen.
  bool get endsSession => code == 'unauthorized' || code == 'session_expired';

  /// A server-side (5xx) failure that may succeed if tried again.
  bool get isRetryable => (statusCode ?? 0) >= 500;

  /// Maps an `{ ok:false, error:{ code, message } }` envelope to an
  /// exception by its `error.code` (API v1.2 error codes). Used when the
  /// envelope arrives with an HTTP 2xx status.
  factory ApiException.fromCode(
    String? code,
    String? message, {
    int? statusCode,
  }) {
    final text = message ?? 'Something went wrong. Please try again.';
    return switch (code) {
      'already_taken' ||
      'slot_clash' ||
      'too_late' => ConflictException(text, code: code),
      'not_found' => NotFoundException(text, code: code),
      'validation' || 'invalid_slot' => ValidationException(
        text,
        statusCode: statusCode ?? 422,
        code: code,
      ),
      'too_many_attempts' => RateLimitedException(text, code: code),
      'unauthorized' ||
      'session_expired' ||
      'token_expired' ||
      'invalid_credentials' => UnauthorizedException(text, code: code),
      'not_a_panel' ||
      'account_inactive' ||
      'panel_inactive' => ForbiddenException(text, code: code),
      'server_error' || 'booking_failed' || 'not_ready' => ServerException(
        text,
        statusCode: statusCode ?? 500,
        code: code,
      ),
      _ => UnknownApiException(text, statusCode: statusCode, code: code),
    };
  }

  static ApiException from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) return _fromDio(error);
    return UnknownApiException(error.toString());
  }

  static ApiException _fromDio(DioException e) {
    final inner = e.error;
    if (inner is ApiException) return inner;

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const TimeoutApiException();
      case DioExceptionType.connectionError:
        return const NetworkException();
      case DioExceptionType.cancel:
        return const CancelledException();
      case DioExceptionType.badCertificate:
        return const NetworkException(
          'Secure connection failed. Check your network and try again.',
        );
      default:
        break;
    }

    final response = e.response;
    if (response == null) return const NetworkException();

    final status = response.statusCode ?? 0;
    final (code, serverMessage) = readError(response.data);

    return switch (status) {
      400 || 422 => ValidationException(
        serverMessage ?? 'Some details are not valid. Please check.',
        statusCode: status,
        code: code,
      ),
      401 => UnauthorizedException(
        serverMessage ?? 'Your session has expired. Please sign in again.',
        code: code,
      ),
      403 => ForbiddenException(
        serverMessage ?? 'You do not have access to this.',
        code: code,
      ),
      404 => NotFoundException(
        serverMessage ?? 'This is no longer available.',
        code: code,
      ),
      409 => ConflictException(
        serverMessage ?? 'This is no longer available.',
        code: code,
      ),
      429 => RateLimitedException(
        serverMessage ?? 'Too many attempts. Please wait and try again.',
        code: code,
      ),
      >= 500 => ServerException(
        serverMessage ?? 'Something went wrong on our side. Please try again.',
        statusCode: status,
        code: code,
      ),
      _ => UnknownApiException(
        serverMessage ?? 'Unexpected error ($status).',
        statusCode: status,
        code: code,
      ),
    };
  }

  /// Reads `{ ok:false, error:{ code, message } }`.
  static (String?, String?) readError(Object? body) {
    if (body is Map && body['error'] is Map) {
      final error = body['error'] as Map;
      final code = error['code'];
      final message = error['message'];
      return (
        code is String ? code : null,
        message is String && message.isNotEmpty ? message : null,
      );
    }
    return (null, null);
  }
}

class NetworkException extends ApiException {
  const NetworkException([
    super.message = 'No internet connection. Check your network and try again.',
  ]);
}

class TimeoutApiException extends ApiException {
  const TimeoutApiException([
    super.message = 'The server took too long to respond. Please try again.',
  ]);
}

class CancelledException extends ApiException {
  const CancelledException([super.message = 'Request cancelled.']);
}

class ValidationException extends ApiException {
  const ValidationException(
    super.message, {
    super.statusCode = 422,
    super.code,
  });
}

class UnauthorizedException extends ApiException {
  const UnauthorizedException(super.message, {super.code})
    : super(statusCode: 401);
}

class ForbiddenException extends ApiException {
  const ForbiddenException(super.message, {super.code})
    : super(statusCode: 403);
}

class NotFoundException extends ApiException {
  const NotFoundException(super.message, {super.code}) : super(statusCode: 404);
}

/// 409: `already_taken`, `slot_clash` or `too_late`. Refresh the list.
class ConflictException extends ApiException {
  const ConflictException(super.message, {super.code}) : super(statusCode: 409);
}

class RateLimitedException extends ApiException {
  const RateLimitedException(super.message, {super.code})
    : super(statusCode: 429);
}

class ServerException extends ApiException {
  const ServerException(super.message, {super.statusCode, super.code});
}

class UnknownApiException extends ApiException {
  const UnknownApiException(super.message, {super.statusCode, super.code});
}
