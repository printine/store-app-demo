import 'package:get/get.dart';

import '../core/services/cart_service.dart';
import '../core/services/checkout_payment_service.dart';
import '../core/services/order_access_service.dart';
import '../core/services/session_service.dart';
import '../data/repositories/address_repository.dart';
import '../data/repositories/catalog_repository.dart';
import '../data/repositories/order_repository.dart';
import '../data/repositories/shipping_repository.dart';
import '../modules/account/password_controller.dart';
import '../modules/account/password_view.dart';
import '../modules/account/delete_account_view.dart';
import '../modules/account/profile_controller.dart';
import '../modules/account/profile_view.dart';
import '../modules/addresses/address_form_controller.dart';
import '../modules/addresses/address_form_view.dart';
import '../modules/addresses/addresses_controller.dart';
import '../modules/addresses/addresses_view.dart';
import '../modules/information/information_view.dart';
import '../modules/auth/auth_controller.dart';
import '../modules/auth/forgot_password_view.dart';
import '../modules/auth/login_view.dart';
import '../modules/auth/register_view.dart';
import '../modules/checkout/checkout_controller.dart';
import '../modules/checkout/checkout_view.dart';
import '../modules/checkout/payment_view.dart';
import '../modules/language/language_view.dart';
import '../modules/not_found/not_found_view.dart';
import '../modules/orders/order_detail_controller.dart';
import '../modules/orders/order_detail_view.dart';
import '../modules/orders/order_lookup_controller.dart';
import '../modules/orders/order_lookup_view.dart';
import '../modules/orders/orders_controller.dart';
import '../modules/orders/orders_view.dart';
import '../modules/orders/order_flow_views.dart';
import '../modules/product/product_controller.dart';
import '../modules/product/product_view.dart';
import '../modules/settings/settings_view.dart';
import '../modules/shell/shell_binding.dart';
import '../modules/shell/shell_view.dart';
import 'app_routes.dart';
import 'auth_middleware.dart';

abstract final class AppPages {
  static final List<GetPage<dynamic>> pages = [
    GetPage(name: AppRoutes.information, page: () => const InformationView()),
    GetPage(
      name: AppRoutes.main,
      page: () => const ShellView(),
      binding: ShellBinding(),
    ),
    GetPage(
      name: AppRoutes.language,
      page: () => const LanguageView(),
    ),
    GetPage(
      name: AppRoutes.settings,
      page: () => const SettingsView(),
    ),
    GetPage(
      name: AppRoutes.product,
      page: () => const ProductView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(
          () => ProductController(
            Get.find<CatalogRepository>(),
            Get.find<CartService>(),
          ),
        );
      }),
    ),
    GetPage(
      name: AppRoutes.login,
      page: () => const LoginView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(
          () => AuthController(
            Get.find<SessionService>(),
            Get.find<CartService>(),
          ),
        );
      }),
    ),
    GetPage(
      name: AppRoutes.register,
      page: () => const RegisterView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(
          () => AuthController(
            Get.find<SessionService>(),
            Get.find<CartService>(),
          ),
        );
      }),
    ),
    GetPage(
      name: AppRoutes.forgotPassword,
      page: () => const ForgotPasswordView(),
    ),
    GetPage(
      name: AppRoutes.profile,
      page: () => const ProfileView(),
      middlewares: [AuthMiddleware()],
      binding: BindingsBuilder(() {
        Get.lazyPut(() => ProfileController(Get.find<SessionService>()));
      }),
    ),
    GetPage(
      name: AppRoutes.password,
      page: () => const PasswordView(),
      middlewares: [AuthMiddleware()],
      binding: BindingsBuilder(() {
        Get.lazyPut(() => PasswordController(Get.find<SessionService>()));
      }),
    ),
    GetPage(
      name: AppRoutes.deleteAccount,
      page: () => const DeleteAccountView(),
      middlewares: [AuthMiddleware()],
    ),
    GetPage(
      name: AppRoutes.addresses,
      page: () => const AddressesView(),
      middlewares: [AuthMiddleware()],
      binding: BindingsBuilder(() {
        Get.lazyPut(
          () => AddressesController(Get.find<AddressRepository>()),
        );
      }),
    ),
    GetPage(
      name: AppRoutes.addressNew,
      page: () => const AddressFormView(),
      middlewares: [AuthMiddleware()],
      binding: BindingsBuilder(() {
        Get.lazyPut(
          () => AddressFormController(
            Get.find<AddressRepository>(),
            Get.find<ShippingRepository>(),
          ),
        );
      }),
    ),
    GetPage(
      name: AppRoutes.addressEditPattern,
      page: () => const AddressFormView(),
      middlewares: [AuthMiddleware()],
      binding: BindingsBuilder(() {
        Get.lazyPut(
          () => AddressFormController(
            Get.find<AddressRepository>(),
            Get.find<ShippingRepository>(),
          ),
        );
      }),
    ),
    GetPage(
      name: AppRoutes.checkout,
      page: () => const CheckoutView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(
          () => CheckoutController(
            cart: Get.find<CartService>(),
            session: Get.find<SessionService>(),
            addressRepository: Get.find<AddressRepository>(),
            shippingRepository: Get.find<ShippingRepository>(),
            orderRepository: Get.find<OrderRepository>(),
            orderAccess: Get.find<OrderAccessService>(),
            payments: Get.find<CheckoutPaymentService>(),
          ),
        );
      }),
    ),
    GetPage(name: AppRoutes.payment, page: () => const CheckoutPaymentView()),
    GetPage(
      name: AppRoutes.orders,
      page: () => const OrdersView(),
      middlewares: [AuthMiddleware()],
      binding: BindingsBuilder(() {
        Get.lazyPut(
          () => OrdersController(Get.find<OrderRepository>()),
        );
      }),
    ),
    GetPage(
      name: AppRoutes.orderLookup,
      page: () => const OrderLookupView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(
          () => OrderLookupController(
            Get.find<OrderRepository>(),
            Get.find<OrderAccessService>(),
          ),
        );
      }),
    ),
    GetPage(
        name: AppRoutes.orderSavedPattern,
        page: () => const OrderFlowView(saved: true)),
    GetPage(
        name: AppRoutes.trackingPattern,
        page: () => const OrderFlowView(saved: false)),
    GetPage(name: AppRoutes.claimPattern, page: () => const OrderClaimView()),
    GetPage(
      name: AppRoutes.orderPattern,
      page: () => const OrderDetailView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(
          () => OrderDetailController(
            Get.find<OrderRepository>(),
            Get.find<OrderAccessService>(),
            Get.find<SessionService>(),
          ),
        );
      }),
    ),
  ];

  static final GetPage<dynamic> notFoundPage = GetPage(
    name: AppRoutes.notFound,
    page: () => const NotFoundView(),
  );
}
