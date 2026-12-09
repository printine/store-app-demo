import '../../core/config/api_endpoints.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/store_order.dart';
import 'order_repository.dart';

class HttpOrderRepository implements OrderRepository {
  HttpOrderRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<List<StoreOrder>> fetchAccountOrders() async {
    final json = await _apiClient.getJson(ApiEndpoints.accountOrders);
    final raw = json['orders'];
    if (raw is! List) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    final orders = <StoreOrder>[];
    for (final entry in raw) {
      final parsed = StoreOrder.tryParse(entry, resolveImage: _resolveImage);
      if (parsed != null) orders.add(parsed);
    }
    if (raw.isNotEmpty && orders.isEmpty) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return List.unmodifiable(orders);
  }

  @override
  Future<StoreOrder> fetchOrder(
    String orderNo, {
    String? accessToken,
  }) async {
    final json = await _apiClient.getJson(
      ApiEndpoints.order(orderNo),
      queryParameters: accessToken == null || accessToken.isEmpty
          ? null
          : {'access_token': accessToken},
    );
    return _order(json);
  }

  @override
  Future<StoreOrder> claimOrder({
    required String orderNo,
    required String accessToken,
  }) async {
    final json = await _apiClient.postJson(
      ApiEndpoints.accountOrders,
      data: {'orderNo': orderNo, 'accessToken': accessToken},
    );
    return _order(json);
  }

  @override
  Future<OrderCreated> createOrder(CheckoutRequest request) async {
    final json = await _apiClient.postJson(
      ApiEndpoints.orders,
      data: request.toJson(),
    );
    final parsed = OrderCreated.tryParse(json, resolveImage: _resolveImage);
    if (parsed == null) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return parsed;
  }

  StoreOrder _order(Map<String, dynamic> json) {
    final order =
        StoreOrder.tryParse(json['order'], resolveImage: _resolveImage);
    if (order == null) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return order;
  }

  String? _resolveImage(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    final parsed = Uri.tryParse(value.trim());
    if (parsed == null) return null;
    final uri = _apiClient.apiOrigin.resolveUri(parsed);
    return uri.scheme == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty
        ? uri.toString()
        : null;
  }
}
