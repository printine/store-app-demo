import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/services/session_service.dart';

class ProfileController extends GetxController {
  ProfileController(this._session);

  final SessionService _session;

  final firstName = TextEditingController();
  final lastName = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final Rxn<ApiException> error = Rxn<ApiException>();

  bool get isBusy => _session.isSubmitting.value;

  @override
  void onInit() {
    super.onInit();
    final customer = _session.customer.value;
    firstName.text = customer?.firstName ?? '';
    lastName.text = customer?.lastName ?? '';
    email.text = customer?.email ?? '';
    phone.text = customer?.phone ?? '';
  }

  Future<bool> save() async {
    error.value = null;
    try {
      await _session.updateProfile(
        firstName: firstName.text,
        lastName: lastName.text,
        email: email.text,
        phone: phone.text,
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
    firstName.dispose();
    lastName.dispose();
    email.dispose();
    phone.dispose();
    super.onClose();
  }
}
