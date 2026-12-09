import '../../core/config/api_endpoints.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/services/turnstile_service.dart';
import '../models/customer.dart';
import 'account_repository.dart';

class HttpAccountRepository implements AccountRepository {
  HttpAccountRepository(this._apiClient, {HumanVerification? verification})
      : _verification = verification ?? TurnstileService(_apiClient);

  final ApiClient _apiClient;
  final HumanVerification _verification;

  @override
  Future<Customer> fetchMe() async {
    return _customer(await _apiClient.getJson(ApiEndpoints.accountMe));
  }

  @override
  Future<Customer> login({
    required String email,
    required String password,
  }) async {
    final tokens = _apiClient.sessionTransport.tokens;
    final ownerGeneration = tokens?.generation;
    final verificationToken =
        await _verification.tokenFor(VerificationAction.login);
    if (ownerGeneration != tokens?.generation) {
      throw const ApiException(ApiFailureKind.cancelled);
    }
    final generation = await tokens?.beginAuthentication();
    final json = await _apiClient.postJson(
      tokens == null ? ApiEndpoints.accountLogin : ApiEndpoints.authToken,
      data: {
        'email': email,
        'password': password,
        if (verificationToken != null) 'turnstileToken': verificationToken,
      },
    );
    final customer = _customer(json);
    if (tokens != null) await tokens.install(json, generation!);
    return customer;
  }

  @override
  Future<Customer> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    final tokens = _apiClient.sessionTransport.tokens;
    final ownerGeneration = tokens?.generation;
    final verificationToken =
        await _verification.tokenFor(VerificationAction.registration);
    if (ownerGeneration != tokens?.generation) {
      throw const ApiException(ApiFailureKind.cancelled);
    }
    final json = await _apiClient.postJson(
      ApiEndpoints.accountRegister,
      data: {
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'password': password,
        if (verificationToken != null) 'turnstileToken': verificationToken,
      },
    );
    if (tokens != null) {
      // The Web register route still returns a cookie. Exchange the entered
      // credentials once; never store the password or retry registration.
      try {
        if (ownerGeneration != tokens.generation) {
          throw const ApiException(ApiFailureKind.cancelled);
        }
        return await login(email: email, password: password);
      } catch (_) {
        throw const AccountCreatedSignInException();
      }
    }
    return _customer(json);
  }

  @override
  Future<void> logout() async {
    final tokens = _apiClient.sessionTransport.tokens;
    if (tokens != null) {
      await tokens.revoke();
    } else {
      await _apiClient.postJson(ApiEndpoints.accountLogout);
    }
  }

  @override
  Future<void> deleteAccount(
      {required String email, String? currentPassword}) async {
    final json = await _apiClient.postJson(ApiEndpoints.accountDelete, data: {
      'confirmation': 'DELETE',
      'email': email,
      if (currentPassword != null) 'currentPassword': currentPassword,
    });
    if (json['ok'] != true || json['deleted'] != true) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
  }

  @override
  Future<Customer> updateProfile({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
  }) async {
    return _customer(
      await _apiClient.patchJson(
        ApiEndpoints.accountMe,
        data: {
          'firstName': firstName,
          'lastName': lastName,
          'email': email,
          'phone': phone,
        },
      ),
    );
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _apiClient.postJson(
      ApiEndpoints.accountPassword,
      data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
  }

  Customer _customer(Map<String, dynamic> json) {
    final customer = Customer.tryParse(json['customer']);
    if (customer == null) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return customer;
  }
}
