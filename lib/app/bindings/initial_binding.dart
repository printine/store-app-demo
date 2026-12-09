import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../bootstrap.dart';
import '../routes/app_routes.dart';
import '../core/network/api_client.dart';
import '../core/network/session_transport.dart';
import '../core/services/app_settings_service.dart';
import '../core/services/cart_service.dart';
import '../core/services/checkout_payment_service.dart';
import '../core/services/payment_browser.dart';
import '../core/services/order_access_service.dart';
import '../core/services/session_service.dart';
import '../core/storage/storage_service.dart';
import '../data/repositories/account_repository.dart';
import '../data/repositories/address_repository.dart';
import '../data/repositories/cart_repository.dart';
import '../data/repositories/catalog_repository.dart';
import '../data/repositories/checkout_payment_repository.dart';
import '../data/repositories/order_repository.dart';
import '../data/repositories/shipping_repository.dart';

/// Application-level services are registered once, before the shell opens.
class InitialBinding extends Bindings {
  InitialBinding(this.appDependencies);

  final AppDependencies appDependencies;

  @override
  void dependencies() {
    Get.put<StorageService>(appDependencies.storage, permanent: true);
    Get.put<AppSettingsService>(appDependencies.settings, permanent: true);
    Get.put<SessionTransport>(
      appDependencies.sessionTransport,
      permanent: true,
    );
    Get.put<ApiClient>(appDependencies.apiClient, permanent: true);
    Get.put<CatalogRepository>(
      appDependencies.catalogRepository,
      permanent: true,
    );
    Get.put<AccountRepository>(
      appDependencies.accountRepository,
      permanent: true,
    );
    Get.put<CartRepository>(
      appDependencies.cartRepository,
      permanent: true,
    );
    Get.put<AddressRepository>(
      appDependencies.addressRepository,
      permanent: true,
    );
    Get.put<ShippingRepository>(
      appDependencies.shippingRepository,
      permanent: true,
    );
    Get.put<OrderRepository>(
      appDependencies.orderRepository,
      permanent: true,
    );

    final session = Get.put<SessionService>(
      SessionService(
        appDependencies.accountRepository,
        appDependencies.sessionTransport,
      ),
      permanent: true,
    );
    Get.put<CartService>(
      CartService(
        cartRepository: appDependencies.cartRepository,
        catalogRepository: appDependencies.catalogRepository,
        session: session,
        storage: appDependencies.storage,
      ),
      permanent: true,
    );
    Get.put<OrderAccessService>(OrderAccessService(), permanent: true);
    late final CheckoutPaymentService payments;
    payments = CheckoutPaymentService(
      orders: appDependencies.orderRepository,
      repository:
          appDependencies.paymentRepository ?? const NoCheckoutPayments(),
      session: session,
      cart: Get.find<CartService>(),
      storage: appDependencies.storage,
      orderAccess: Get.find<OrderAccessService>(),
      storeFactory: appDependencies.paymentStoreFactory,
      browser: appDependencies.paymentBrowser ?? NativePaymentBrowser(),
      apiOrigin: appDependencies.config.apiOrigin,
      onReturn: (number) => WidgetsBinding.instance.addPostFrameCallback((_) {
        final record = payments.active.value;
        if (record?.orderNo != number || record?.owner != payments.currentOwner)
          return;
        final route = AppRoutes.paymentFor(number);
        if (Get.currentRoute != route &&
            Get.currentRoute != AppRoutes.orderSavedFor(number)) {
          Get.toNamed(route);
        }
      }),
    );
    Get.put<CheckoutPaymentService>(payments, permanent: true);
    session.onAccountDeleted = payments.forgetDeletedAccount;
  }
}
