/// Public catalog and authenticated consumer APIs.
abstract final class ApiEndpoints {
  static const String catalog = '/api/store/catalog';
  static const String cartProducts = '/api/store/cart-products';
  static const String products = '/api/store/products';
  static String product(String id) =>
      '/api/store/products/${Uri.encodeComponent(id)}';
  static const String shippingDestinations = '/api/store/shipping/destinations';
  static const String shippingQuotes = '/api/store/shipping/quotes';
  static const String shippingValidate = '/api/store/shipping/validate';

  static const String accountLogin = '/api/store/account/login';
  static const String turnstileConfig = '/api/turnstile/config';
  static const String turnstileApp = '/api/turnstile/app';
  static const String authToken = '/api/store/auth/token';
  static const String authRefresh = '/api/store/auth/refresh';
  static const String authRevoke = '/api/store/auth/revoke';
  static const String accountRegister = '/api/store/account/register';
  static const String accountLogout = '/api/store/account/logout';
  static const String accountMe = '/api/store/account/me';
  static const String accountPassword = '/api/store/account/password';
  static const String accountDelete = '/api/store/account/delete';
  static const String accountCart = '/api/store/account/cart';
  static const String accountAddresses = '/api/store/account/addresses';
  static const String accountOrders = '/api/store/account/orders';
  static const String orders = '/api/store/orders';
  static const String checkoutConfig = '/api/store/checkout/config';
  static const String cancelStripeCheckout =
      '/api/store/checkout/stripe/cancel';
  static const String confirmStripeCheckout =
      '/api/store/checkout/stripe/confirm';
  static const String customizationContext = '/api/store/customization-context';
  static const String customizations = '/api/store/customizations';
  static const String easyCustomizations = '/api/store/easy-customizations';
  static const String customizationImages = '/api/store/customization-images';

  static String customization(String id) =>
      '$customizations/${Uri.encodeComponent(id)}';
  static String customizationPreview(String id) =>
      '${customization(id)}/preview';
  static String easyCustomizationPreview(String id) =>
      '$easyCustomizations/${Uri.encodeComponent(id)}/preview';

  static String address(String id) =>
      '$accountAddresses/${Uri.encodeComponent(id)}';

  static String order(String orderNo) =>
      '$orders/${Uri.encodeComponent(orderNo)}';
}
