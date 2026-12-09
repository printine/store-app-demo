import 'dart:io';

import 'package:dio/dio.dart';

/// Coarse, user-safe failure categories. Raw server bodies, cookies and request
/// payloads are deliberately not retained in the exception.
enum ApiFailureKind {
  network,
  timeout,
  cancelled,
  unauthorized,
  forbidden,
  notFound,
  conflict,
  payloadTooLarge,
  unsupportedMedia,
  rateLimited,
  server,
  badResponse,
  invalidResponse,
  unknown,
}

class ApiException implements Exception {
  const ApiException(this.kind,
      {this.statusCode,
      this.requestNotSent = false,
      this.restartCheckout = false});

  final ApiFailureKind kind;
  final int? statusCode;

  /// Only established for failures before the native adapter sends HTTP data.
  /// A closed response connection or receive/send timeout is ambiguous.
  final bool requestNotSent;
  final bool restartCheckout;

  static ApiException fromDio(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
        return const ApiException(ApiFailureKind.timeout, requestNotSent: true);
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(ApiFailureKind.timeout);
      case DioExceptionType.badCertificate:
        return const ApiException(ApiFailureKind.network);
      case DioExceptionType.connectionError:
        return ApiException(ApiFailureKind.network,
            requestNotSent:
                error.response == null && error.error is SocketException);
      case DioExceptionType.cancel:
        return const ApiException(ApiFailureKind.cancelled);
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode;
        final body = error.response?.data;
        if (body is Map && body['code'] == 'ACCOUNT_DELETE_REAUTH_REQUIRED') {
          return const AccountDeletionReauthenticationException();
        }
        if (body is Map &&
            const {
              'TURNSTILE_VERIFICATION_FAILED',
              'TURNSTILE_CONFIGURATION_ERROR',
              'TURNSTILE_UNAVAILABLE',
              'TURNSTILE_RATE_LIMITED'
            }.contains(body['code'])) {
          return VerificationException(body['code'] == 'TURNSTILE_RATE_LIMITED'
              ? 'rateLimited'
              : body['code'] == 'TURNSTILE_VERIFICATION_FAILED'
                  ? 'failed'
                  : 'unavailable');
        }
        return ApiException(_kindForStatus(status),
            statusCode: status,
            restartCheckout: body is Map && body['restart'] == true);
      case DioExceptionType.unknown:
        return const ApiException(ApiFailureKind.unknown);
    }
  }

  static ApiFailureKind _kindForStatus(int? status) {
    if (status == null) return ApiFailureKind.unknown;
    if (status == 401) return ApiFailureKind.unauthorized;
    if (status == 403) return ApiFailureKind.forbidden;
    if (status == 404) return ApiFailureKind.notFound;
    if (status == 409) return ApiFailureKind.conflict;
    if (status == 413) return ApiFailureKind.payloadTooLarge;
    if (status == 415) return ApiFailureKind.unsupportedMedia;
    if (status == 429) return ApiFailureKind.rateLimited;
    if (status >= 500) return ApiFailureKind.server;
    return ApiFailureKind.badResponse;
  }

  @override
  String toString() {
    final code = statusCode == null ? '' : ', status: $statusCode';
    return 'ApiException($kind$code)';
  }
}

/// Only fixed, localizable reasons are shown; provider messages stay private.
class VerificationException extends ApiException {
  const VerificationException(this.reason) : super(ApiFailureKind.forbidden);
  final String reason;
}

/// Registration succeeded, but establishing its native session did not.
/// The user should sign in rather than submit registration again.
class AccountCreatedSignInException extends ApiException {
  const AccountCreatedSignInException() : super(ApiFailureKind.unknown);
}

class AccountDeletionReauthenticationException extends ApiException {
  const AccountDeletionReauthenticationException()
      : super(ApiFailureKind.conflict);
}

/// The server confirmed deletion; reporting this as a failed deletion would
/// incorrectly encourage the user to repeat an irreversible operation.
class AccountDeletedCleanupException extends ApiException {
  const AccountDeletedCleanupException() : super(ApiFailureKind.unknown);
}
