import 'package:get/get.dart';

import '../core/network/api_exception.dart';
import 'widgets/foundation/app_states.dart';

String? requiredValidator(String? value) {
  if (value == null || value.trim().isEmpty) return 'validation.required'.tr;
  return null;
}

String? emailValidator(String? value) {
  final trimmed = value?.trim() ?? '';
  if (trimmed.isEmpty) return 'validation.required'.tr;
  final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed);
  return valid ? null : 'validation.email'.tr;
}

String? passwordValidator(String? value) {
  final length = value?.length ?? 0;
  if (length < 12 || length > 128) return 'validation.password'.tr;
  return null;
}

String authErrorText(ApiException? error, {bool registering = false}) {
  if (error is AccountCreatedSignInException) return 'auth.createdSignIn'.tr;
  switch (error?.kind) {
    case ApiFailureKind.unauthorized:
      return registering
          ? localizeApiFailure(error)
          : 'auth.invalidCredentials'.tr;
    case ApiFailureKind.conflict:
      return registering ? 'auth.emailInUse'.tr : localizeApiFailure(error);
    default:
      return localizeApiFailure(error);
  }
}
