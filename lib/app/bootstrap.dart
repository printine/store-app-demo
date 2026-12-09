import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/network/guest_cookie_jar.dart';
import 'core/network/session_transport.dart';
import 'core/services/app_settings_service.dart';
import 'core/services/checkout_payment_service.dart';
import 'core/services/payment_browser.dart';
import 'core/services/turnstile_service.dart';
import 'modules/auth/verification_sheet.dart';
import 'core/storage/preferences_backend.dart';
import 'core/storage/secure_session_store.dart';
import 'core/storage/storage_service.dart';
import 'data/repositories/address_repository.dart';
import 'data/repositories/account_repository.dart';
import 'data/repositories/cart_repository.dart';
import 'data/repositories/catalog_repository.dart';
import 'data/repositories/checkout_payment_repository.dart';
import 'data/repositories/http_account_repository.dart';
import 'data/repositories/http_address_repository.dart';
import 'data/repositories/http_cart_repository.dart';
import 'data/repositories/http_catalog_repository.dart';
import 'data/repositories/http_order_repository.dart';
import 'data/repositories/http_shipping_repository.dart';
import 'data/repositories/order_repository.dart';
import 'data/repositories/shipping_repository.dart';

/// Composition root values passed into the GetX initial binding.
class AppDependencies {
  AppDependencies({
    required this.config,
    required this.storage,
    required this.settings,
    required this.sessionTransport,
    required this.apiClient,
    required this.catalogRepository,
    required this.accountRepository,
    required this.cartRepository,
    required this.addressRepository,
    required this.shippingRepository,
    required this.orderRepository,
    this.paymentRepository,
    this.paymentStoreFactory,
    this.paymentBrowser,
  });

  final AppConfig config;
  final StorageService storage;
  final AppSettingsService settings;
  final SessionTransport sessionTransport;
  final ApiClient apiClient;
  final CatalogRepository catalogRepository;
  final AccountRepository accountRepository;
  final CartRepository cartRepository;
  final AddressRepository addressRepository;
  final ShippingRepository shippingRepository;
  final OrderRepository orderRepository;
  final CheckoutPaymentRepository? paymentRepository;
  final PaymentStoreFactory? paymentStoreFactory;
  final PaymentBrowser? paymentBrowser;

  static Future<AppDependencies> bootstrap() async {
    final config = AppConfig.production();
    final storage = StorageService(
      GetStorageBackend(config.storageContainer),
    );
    await storage.init();

    final settings = AppSettingsService(storage);
    final sessionTransport = SessionTransport(
      cookieJar: GuestCookieJar(
        origin: config.apiOrigin,
        store: PlatformSessionStore(
          '${config.environment}|${config.storeId}|${config.apiOrigin.origin}|guest-design-v1',
        ),
      ),
      tokenStore: PlatformSessionStore(
        '${config.environment}|${config.storeId}|${config.apiOrigin.origin}',
      ),
    );
    try {
      // Restore bounded local state before runApp. Server validation remains
      // asynchronous; a temporary secure-store failure is retried by restore.
      await sessionTransport.tokens!.initialize();
    } catch (_) {
      // Never erase credentials or fall back to plaintext after a read failure.
    }
    final apiClient = ApiClient(
      config: config,
      sessionTransport: sessionTransport,
    );
    final catalogRepository = HttpCatalogRepository(
      apiClient: apiClient,
      apiOrigin: config.apiOrigin,
    );
    final accountRepository = HttpAccountRepository(apiClient,
        verification:
            TurnstileService(apiClient, present: showVerificationChallenge));
    final cartRepository = HttpCartRepository(apiClient);
    final addressRepository = HttpAddressRepository(apiClient);
    final shippingRepository = HttpShippingRepository(apiClient);
    final orderRepository = HttpOrderRepository(apiClient);

    return AppDependencies(
      config: config,
      storage: storage,
      settings: settings,
      sessionTransport: sessionTransport,
      apiClient: apiClient,
      catalogRepository: catalogRepository,
      accountRepository: accountRepository,
      cartRepository: cartRepository,
      addressRepository: addressRepository,
      shippingRepository: shippingRepository,
      orderRepository: orderRepository,
      paymentRepository: HttpCheckoutPaymentRepository(apiClient),
      paymentStoreFactory: (owner) => PlatformSessionStore(
          '${config.environment}|${config.storeId}|${config.apiOrigin.origin}|checkout-payment-v1|$owner'),
    );
  }
}
