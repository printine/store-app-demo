import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/services/session_service.dart';

class PasswordController extends GetxController {
  PasswordController(this._session);

  final SessionService _session;

  final current = TextEditingController();
  final next = TextEditingController();
  final confirm = TextEditingController();
  final Rxn<ApiException> error = Rxn<ApiException>();

  bool get isBusy => _session.isSubmitting.value;

  Future<bool> submit() async {
    error.value = null;
    try {
      await _session.changePassword(
        currentPassword: current.text,
        newPassword: next.text,
      );
      return true;
    } on ApiException catch (failure) {
      error.value = failure;
      return false;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      return false;
    }
  }

  @override
  void onClose() {
    current.dispose();
    next.dispose();
    confirm.dispose();
    super.onClose();
  }
}
