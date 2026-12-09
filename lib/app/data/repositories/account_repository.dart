import '../models/customer.dart';

abstract interface class AccountRepository {
  Future<Customer> fetchMe();

  Future<Customer> login({
    required String email,
    required String password,
  });

  Future<Customer> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  });

  Future<void> logout();

  Future<void> deleteAccount({required String email, String? currentPassword});

  Future<Customer> updateProfile({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
  });

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });
}
