import 'package:get/get.dart';

import '../../core/models/load_phase.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/store_order.dart';
import '../../data/repositories/order_repository.dart';

enum OrderFilter {
  all('orders.filterAll'),
  production('orders.filterProduction'),
  shipped('orders.filterShipped'),
  delivered('orders.filterDelivered');

  const OrderFilter(this.labelKey);
  final String labelKey;

  bool matches(StoreOrder order) {
    final status = order.status.trim().toLowerCase();
    return switch (this) {
      all => true,
      production => ['in production', 'preparing shipment'].contains(status),
      shipped => ['shipped', 'partially shipped'].contains(status),
      delivered => status == 'delivered',
    };
  }
}

class OrdersController extends GetxController {
  OrdersController(this._repository);

  final OrderRepository _repository;

  final Rx<LoadPhase> phase = LoadPhase.loading.obs;
  final RxList<StoreOrder> orders = <StoreOrder>[].obs;
  final Rxn<ApiException> error = Rxn<ApiException>();
  final Rx<OrderFilter> filter = OrderFilter.all.obs;

  List<StoreOrder> get filteredOrders =>
      orders.where(filter.value.matches).toList(growable: false);

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    phase.value = LoadPhase.loading;
    error.value = null;
    try {
      final result = await _repository.fetchAccountOrders();
      orders.assignAll(result);
      phase.value = result.isEmpty ? LoadPhase.empty : LoadPhase.ready;
    } on ApiException catch (failure) {
      error.value = failure;
      phase.value = LoadPhase.error;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      phase.value = LoadPhase.error;
    }
  }
}
