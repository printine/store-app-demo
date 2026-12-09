/// A navigation hint, never proof of payment. It must match a saved checkout.
class PaymentReturn {
  const PaymentReturn(
      {required this.cancelled,
      required this.state,
      required this.orderNo,
      this.sessionId});
  final bool cancelled;
  final String state;
  final String orderNo;
  final String? sessionId;

  static PaymentReturn? tryParse(Uri uri, {Uri? apiOrigin}) {
    try {
      return _parse(uri, apiOrigin: apiOrigin);
    } on FormatException {
      return null;
    } on StateError {
      return null;
    }
  }

  static PaymentReturn? _parse(Uri uri, {Uri? apiOrigin}) {
    if (uri.toString().length > 2048 ||
        uri.hasFragment ||
        uri.userInfo.isNotEmpty ||
        uri.queryParametersAll.values.any((values) => values.length != 1))
      return null;
    String? result;
    if (uri.scheme == 'com.printine.index' &&
        uri.host == 'checkout' &&
        !uri.hasPort &&
        (uri.path == '/success' || uri.path == '/cancel')) {
      result = uri.path.substring(1);
    } else if (apiOrigin != null &&
        uri.scheme == 'https' &&
        uri.hasAuthority &&
        uri.origin == apiOrigin.origin &&
        uri.path == '/api/store/checkout/app-return') {
      result = uri.queryParameters['result'];
    } else {
      return null;
    }
    final params = uri.queryParameters;
    if (params['result'] != null && params['result'] != result) return null;
    if (params.keys.any((key) =>
            !{'result', 'state', 'order', 'session_id'}.contains(key)) ||
        result != 'success' && result != 'cancel') return null;
    final state = params['state'];
    final number = params['order'];
    final session = params['session_id'];
    if (!validPaymentReturnState(state) ||
        number == null ||
        !RegExp(r'^P[A-Z0-9]{6,24}$').hasMatch(number) ||
        result == 'success' && !validCheckoutSessionId(session) ||
        session != null && !validCheckoutSessionId(session)) return null;
    return PaymentReturn(
        cancelled: result == 'cancel',
        state: state!,
        orderNo: number,
        sessionId: session);
  }
}

bool validPaymentReturnState(Object? value) =>
    value is String &&
    RegExp(r'^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$')
        .hasMatch(value);
bool validCheckoutSessionId(Object? value) =>
    value is String && RegExp(r'^cs_test_[A-Za-z0-9]{10,200}$').hasMatch(value);

class PaymentConfirmation {
  const PaymentConfirmation({required this.orderNo, required this.paid});
  final String orderNo;
  final bool paid;
}
