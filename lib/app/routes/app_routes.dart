abstract final class AppRoutes {
  static const String main = '/main';
  static const String language = '/language';
  static const String settings = '/settings';
  static const String product = '/products/:productId';
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String forgotPassword = '/auth/forgot-password';
  static const String profile = '/account/profile';
  static const String password = '/account/password';
  static const String deleteAccount = '/account/delete';
  static const String addresses = '/account/addresses';
  static const String addressNew = '/account/addresses/new';
  static const String addressEditPattern = '/account/addresses/:addressId/edit';
  static const String checkout = '/checkout';
  static const String payment = '/checkout/payment/:orderNo';
  static String paymentFor(String orderNo) =>
      '/checkout/payment/${Uri.encodeComponent(orderNo)}';
  static const String orders = '/account/orders';
  static const String orderLookup = '/orders/lookup';
  static const String orderSavedPattern = '/orders/:orderNo/saved';
  static const String trackingPattern = '/orders/:orderNo/tracking';
  static const String claimPattern = '/orders/:orderNo/claim';
  static String orderSavedFor(String number) =>
      '/orders/${Uri.encodeComponent(number)}/saved';
  static String trackingFor(String number) =>
      '/orders/${Uri.encodeComponent(number)}/tracking';
  static String claimFor(String number) =>
      '/orders/${Uri.encodeComponent(number)}/claim';
  static const String orderPattern = '/orders/:orderNo';
  static const String information = '/information/:page';
  static String info(String page) =>
      '/information/${Uri.encodeComponent(page)}';
  static const String notFound = '/not-found';

  static String productFor(String productId) =>
      '/products/${Uri.encodeComponent(productId)}';

  static String addressEdit(String addressId) =>
      '/account/addresses/${Uri.encodeComponent(addressId)}/edit';

  static String orderFor(String orderNo) =>
      '/orders/${Uri.encodeComponent(orderNo)}';
}
