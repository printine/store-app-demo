import '../../core/config/api_endpoints.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/store_order.dart';
import '../models/payment_return.dart';

abstract interface class CheckoutPaymentRepository {
  Future<bool> stripeEnabled();
  Future<OrderPaymentStatus> cancel(String orderNo, String accessToken);
  Future<PaymentConfirmation> confirm(
      String sessionId, String orderNo, String accessToken);
}

class HttpCheckoutPaymentRepository implements CheckoutPaymentRepository {
  HttpCheckoutPaymentRepository(this.api);
  final ApiClient api;

  @override
  Future<PaymentConfirmation> confirm(
      String sessionId, String orderNo, String accessToken) async {
    if (!validCheckoutSessionId(sessionId))
      throw const ApiException(ApiFailureKind.invalidResponse);
    final json = await api.postJson(ApiEndpoints.confirmStripeCheckout, data: {
      'sessionId': sessionId,
      'orderNo': orderNo,
      'accessToken': accessToken
    });
    final status = OrderPaymentStatus.parse(json['paymentStatus']);
    if (json['orderNo'] != orderNo ||
        !{
          OrderPaymentStatus.pending,
          OrderPaymentStatus.paid,
          OrderPaymentStatus.expired
        }.contains(status)) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return PaymentConfirmation(
        orderNo: orderNo, paid: status == OrderPaymentStatus.paid);
  }

  @override
  Future<bool> stripeEnabled() async {
    final json = await api.getJson(ApiEndpoints.checkoutConfig);
    if (json['stripe'] is! bool)
      throw const ApiException(ApiFailureKind.invalidResponse);
    return json['stripe'] as bool;
  }

  @override
  Future<OrderPaymentStatus> cancel(String orderNo, String accessToken) async {
    final json = await api.postJson(ApiEndpoints.cancelStripeCheckout,
        data: {'orderNo': orderNo, 'accessToken': accessToken});
    final status = OrderPaymentStatus.parse(json['paymentStatus']);
    if (json['paymentStatus'] == null || status == OrderPaymentStatus.unknown) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return status;
  }
}

/// Explicitly disabled dependency for local fixtures without a payment backend.
class NoCheckoutPayments implements CheckoutPaymentRepository {
  const NoCheckoutPayments();
  @override
  Future<bool> stripeEnabled() async => false;
  @override
  Future<OrderPaymentStatus> cancel(String orderNo, String accessToken) async =>
      throw const ApiException(ApiFailureKind.invalidResponse);
  @override
  Future<PaymentConfirmation> confirm(
          String sessionId, String orderNo, String accessToken) async =>
      throw const ApiException(ApiFailureKind.invalidResponse);
}
