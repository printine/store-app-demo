import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../data/models/customer.dart';
import '../../data/repositories/account_repository.dart';
import '../network/api_exception.dart';
import '../network/session_transport.dart';
import '../network/guest_cookie_jar.dart';
import 'order_access_service.dart';

/// Customer identity is revalidated by the server after a restart.
class SessionService extends GetxService with WidgetsBindingObserver {
  SessionService(this._accountRepository, this._sessionTransport) {
    _sessionTransport.tokens?.onInvalidated = _dropIdentity;
    customer.value = _sessionTransport.tokens?.cachedCustomer;
    if (_sessionTransport.tokens?.isKnownGuest == true) {
      isRestoring.value = false;
    }
  }

  int _revision = 0;
  int _authenticationAttempt = 0;
  Future<void>? _restoring;
  Future<void> Function(String customerId)? onAccountDeleted;

  void _dropIdentity() {
    _revision++;
    customer.value = null;
    isRestoring.value = false;
    if (Get.isRegistered<OrderAccessService>()) {
      Get.find<OrderAccessService>().clear();
    }
  }

  final AccountRepository _accountRepository;
  final SessionTransport _sessionTransport;

  final Rxn<Customer> customer = Rxn<Customer>();
  final RxBool isRestoring = true.obs;
  final RxBool isSubmitting = false.obs;
  final Rxn<ApiException> lastError = Rxn<ApiException>();

  bool get isAuthenticated => customer.value != null;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        lastError.value != null &&
        !isSubmitting.value) {
      unawaited(restore());
    }
  }

  bool get persistsGuestIdentity =>
      _sessionTransport.cookieJar is GuestCookieJar;

  Future<String?> guestDesignIdentity() async {
    final jar = _sessionTransport.cookieJar;
    return jar is GuestCookieJar ? jar.identity() : null;
  }

  Future<void> restore() async {
    if (_restoring != null) return _restoring;
    if (isSubmitting.value) return;
    final future = _restore();
    _restoring = future;
    try {
      await future;
    } finally {
      if (identical(_restoring, future)) _restoring = null;
    }
  }

  Future<void> _restore() async {
    if (_sessionTransport.tokens?.isKnownGuest == true) {
      lastError.value = null;
      isRestoring.value = false;
      return;
    }
    isRestoring.value = true;
    lastError.value = null;
    final revision = _revision;
    try {
      await _sessionTransport.tokens?.initialize();
      if (revision != _revision) return;
      if (_sessionTransport.tokens?.isKnownGuest == true) return;
      customer.value ??= _sessionTransport.tokens?.cachedCustomer;
      final restored = await _accountRepository.fetchMe();
      if (revision == _revision) {
        customer.value = restored;
        await _sessionTransport.tokens?.cacheCustomer(restored);
      }
    } on ApiException catch (error) {
      if (revision == _revision) {
        if (error.kind == ApiFailureKind.unauthorized) {
          await clearSession();
        } else {
          lastError.value = error;
        }
      }
    } catch (_) {
      if (revision == _revision) {
        lastError.value = const ApiException(ApiFailureKind.unknown);
      }
    } finally {
      isRestoring.value = false;
    }
  }

  Future<Customer> login({
    required String email,
    required String password,
  }) async {
    return _runAuth(
      () => _accountRepository.login(email: email, password: password),
    );
  }

  Future<Customer> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    return _runAuth(
      () => _accountRepository.register(
        firstName: firstName,
        lastName: lastName,
        email: email,
        password: password,
      ),
    );
  }

  Future<Customer> updateProfile({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
  }) async {
    isSubmitting.value = true;
    lastError.value = null;
    try {
      final updated = await _accountRepository.updateProfile(
        firstName: firstName,
        lastName: lastName,
        email: email,
        phone: phone,
      );
      customer.value = updated;
      await _sessionTransport.tokens?.cacheCustomer(updated);
      return updated;
    } on ApiException catch (error) {
      lastError.value = error;
      if (error.kind == ApiFailureKind.unauthorized) await clearSession();
      rethrow;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    isSubmitting.value = true;
    lastError.value = null;
    try {
      await _accountRepository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      await clearSession();
    } on ApiException catch (error) {
      lastError.value = error;
      rethrow;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> logout() async {
    final authenticationAttempt = _authenticationAttempt;
    try {
      await _accountRepository.logout();
    } catch (_) {
      // Local session must still be dropped even if the network request fails.
    } finally {
      // Local native logout can finish before remote revoke. A subsequent
      // sign-in belongs to a new attempt and must survive that late response.
      if (_authenticationAttempt == authenticationAttempt) await clearSession();
    }
  }

  Future<void> deleteAccount({
    required String expectedCustomerId,
    required String email,
    String? currentPassword,
  }) async {
    if (isSubmitting.value || customer.value?.id != expectedCustomerId) {
      throw const ApiException(ApiFailureKind.cancelled);
    }
    final revision = ++_revision;
    isSubmitting.value = true;
    var deleted = false;
    try {
      await _accountRepository.deleteAccount(
          email: email, currentPassword: currentPassword);
      deleted = true;
      try {
        await onAccountDeleted?.call(expectedCustomerId);
      } finally {
        if (_revision == revision && customer.value?.id == expectedCustomerId) {
          await clearSession();
        }
      }
    } on ApiException catch (error) {
      if (deleted) throw const AccountDeletedCleanupException();
      if (error.kind == ApiFailureKind.unauthorized && _revision == revision) {
        await clearSession();
      }
      rethrow;
    } catch (_) {
      if (deleted) throw const AccountDeletedCleanupException();
      rethrow;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> clearSession() async {
    _dropIdentity();
    lastError.value = null;
    await _sessionTransport.clear(preserveGuest: true);
  }

  Future<Customer> _runAuth(Future<Customer> Function() operation) async {
    if (isSubmitting.value) {
      throw const ApiException(ApiFailureKind.cancelled);
    }
    _authenticationAttempt++;
    _revision++;
    isSubmitting.value = true;
    lastError.value = null;
    try {
      final result = await operation();
      customer.value = result;
      return result;
    } on ApiException catch (error) {
      lastError.value = error;
      rethrow;
    } finally {
      isSubmitting.value = false;
    }
  }
}
