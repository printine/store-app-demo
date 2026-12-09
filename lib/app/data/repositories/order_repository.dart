import '../models/store_order.dart';

abstract interface class OrderRepository {
  Future<List<StoreOrder>> fetchAccountOrders();

  Future<StoreOrder> fetchOrder(String orderNo, {String? accessToken});

  Future<StoreOrder> claimOrder({
    required String orderNo,
    required String accessToken,
  });

  Future<OrderCreated> createOrder(CheckoutRequest request);
}
