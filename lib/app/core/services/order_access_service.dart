import 'package:get/get.dart';

/// Guest order access tokens are kept in memory only, never in GetStorage.
/// The token is used for `/orders/:orderNo?access_token=...` and claimed-order
/// requests during this process.
class OrderAccessService extends GetxService {
  final Map<String, String> _tokens = {};

  void remember(String orderNo, String accessToken) {
    if (orderNo.isEmpty || accessToken.isEmpty) return;
    _tokens[orderNo] = accessToken;
  }

  String? tokenFor(String orderNo) => _tokens[orderNo];

  void forget(String orderNo) {
    _tokens.remove(orderNo);
  }

  void clear() {
    _tokens.clear();
  }
}
