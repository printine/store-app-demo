import 'dart:convert';

import 'store_order.dart';
import 'payment_return.dart';

/// A scoped, encrypted browser handoff. It never contains card information.
class PendingPayment {
  const PendingPayment(
      {required this.id,
      required this.owner,
      required this.orderNo,
      required this.accessToken,
      required this.url,
      this.sessionId,
      this.returnState});
  final String id;
  final String owner;
  final String orderNo;
  final String accessToken;
  final Uri url;
  final String? sessionId;
  final String? returnState;
  String encode() => jsonEncode({
        'schemaVersion': 2,
        'id': id,
        'owner': owner,
        'orderNo': orderNo,
        'accessToken': accessToken,
        'url': url.toString(),
        if (sessionId != null) 'sessionId': sessionId,
        if (returnState != null) 'returnState': returnState,
      });

  static PendingPayment decode(String raw, String owner) {
    final value = jsonDecode(raw);
    if (raw.length > 4096 ||
        value is! Map ||
        !{1, 2}.contains(value['schemaVersion']) ||
        value['owner'] != owner ||
        value['id'] is! String ||
        !RegExp(r'^[a-f0-9-]{36}$').hasMatch(value['id']) ||
        value['orderNo'] is! String ||
        !RegExp(r'^P[A-Z0-9]{6,24}$').hasMatch(value['orderNo']) ||
        value['accessToken'] is! String ||
        value['accessToken'].isEmpty ||
        value['accessToken'].length > 160 ||
        value['url'] is! String)
      throw const FormatException('Invalid payment record');
    final url = safeStripeCheckoutUrl(value['url']);
    if (url == null) throw const FormatException('Invalid payment URL');
    final sessionId = value['sessionId'];
    final state = value['returnState'];
    if (sessionId != null && !validCheckoutSessionId(sessionId) ||
        state != null &&
            (!validPaymentReturnState(state) || sessionId == null)) {
      throw const FormatException('Invalid payment return');
    }
    return PendingPayment(
        id: value['id'],
        owner: owner,
        orderNo: value['orderNo'],
        accessToken: value['accessToken'],
        url: url,
        sessionId: sessionId as String?,
        returnState: state as String?);
  }
}
