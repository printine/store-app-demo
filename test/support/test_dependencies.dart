import 'package:printine/app/bootstrap.dart';
import 'package:printine/app/core/config/app_config.dart';
import 'package:printine/app/core/network/api_client.dart';
import 'package:printine/app/core/network/session_transport.dart';
import 'package:printine/app/core/services/app_settings_service.dart';
import 'package:printine/app/core/storage/storage_service.dart';
import 'package:printine/app/data/repositories/catalog_repository.dart';

import 'fake_preferences_backend.dart';
import 'fake_repositories.dart';
import 'package:printine/app/data/repositories/shipping_repository.dart';

Future<AppDependencies> createTestDependencies({
  FakePreferencesBackend? backend,
  required CatalogRepository repository,
  FakeAccountRepository? accountRepository,
  FakeCartRepository? cartRepository,
  FakeAddressRepository? addressRepository,
  ShippingRepository? shippingRepository,
  FakeOrderRepository? orderRepository,
}) async {
  final storage = StorageService(
    backend ?? FakePreferencesBackend(),
    initTimeout: const Duration(seconds: 1),
  );
  await storage.init();
  final config = AppConfig(
    apiOrigin: Uri.parse('https://test.printine.dev'),
  );
  final sessionTransport = SessionTransport();
  final apiClient = ApiClient(
    config: config,
    sessionTransport: sessionTransport,
  );
  return AppDependencies(
    config: config,
    storage: storage,
    settings: AppSettingsService(storage),
    sessionTransport: sessionTransport,
    apiClient: apiClient,
    catalogRepository: repository,
    accountRepository: accountRepository ?? FakeAccountRepository(),
    cartRepository: cartRepository ?? FakeCartRepository(),
    addressRepository: addressRepository ?? FakeAddressRepository(),
    shippingRepository: shippingRepository ?? FakeShippingRepository(),
    orderRepository: orderRepository ?? FakeOrderRepository(),
  );
}
