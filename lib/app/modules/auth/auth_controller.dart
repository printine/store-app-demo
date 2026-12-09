import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/services/cart_service.dart';
import '../../core/services/session_service.dart';

class AuthController extends GetxController {
  AuthController(this._session, this._cart);

  final SessionService _session;
  final CartService _cart;

  final Rxn<ApiException> error = Rxn<ApiException>();

  bool get isBusy => _session.isSubmitting.value;

  void reset() {
    error.value = null;
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    if (isBusy) return false;
    error.value = null;
    try {
      await _session.login(email: email.trim(), password: password);
      await _cart.mergeGuestLines();
      return true;
    } on ApiException catch (failure) {
      if (failure is! VerificationException || failure.reason != 'cancelled') {
        error.value = failure;
      }
      return false;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      return false;
    }
  }

  Future<bool> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    if (isBusy) return false;
    error.value = null;
    try {
      await _session.register(
        firstName: firstName.trim(),
        lastName: lastName.trim(),
        email: email.trim(),
        password: password,
      );
      await _cart.mergeGuestLines();
      return true;
    } on ApiException catch (failure) {
      if (failure is! VerificationException || failure.reason != 'cancelled') {
        error.value = failure;
      }
      return false;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      return false;
    }
  }
}
