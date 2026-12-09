import 'package:get/get.dart';

import '../../core/models/load_phase.dart';
import '../../core/network/api_exception.dart';
import '../../core/services/order_access_service.dart';
import '../../core/services/session_service.dart';
import '../../data/models/store_order.dart';
import '../../data/repositories/order_repository.dart';

class OrderDetailController extends GetxController {
  OrderDetailController(
    this._repository,
    this._access,
    this._session,
  );

  final OrderRepository _repository;
  final OrderAccessService _access;
  final SessionService _session;

  final Rx<LoadPhase> phase = LoadPhase.loading.obs;
  final Rxn<StoreOrder> order = Rxn<StoreOrder>();
  final Rxn<ApiException> error = Rxn<ApiException>();
  final RxnString message = RxnString();
  final RxBool isClaiming = false.obs;
  final RxnString accessToken = RxnString();

  late final String orderNo;
  late final bool wasJustCreated;

  bool get canClaim =>
      _session.isAuthenticated &&
      accessToken.value != null &&
      order.value != null;

  @override
  void onInit() {
    super.onInit();
    orderNo = Get.parameters['orderNo'] ?? '';
    final arguments = Get.arguments;
    wasJustCreated = arguments is Map && arguments['created'] == true;
    accessToken.value = _access.tokenFor(orderNo);
    load();
  }

  Future<void> load() async {
    phase.value = LoadPhase.loading;
    error.value = null;
    if (orderNo.isEmpty) {
      phase.value = LoadPhase.error;
      error.value = const ApiException(ApiFailureKind.notFound);
      return;
    }
    try {
      final result = await _repository.fetchOrder(
        orderNo,
        accessToken: accessToken.value,
      );
      order.value = result;
      phase.value = LoadPhase.ready;
    } on ApiException catch (failure) {
      error.value = failure;
      phase.value = LoadPhase.error;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      phase.value = LoadPhase.error;
    }
  }

  Future<bool> claim() async {
    final token = accessToken.value;
    if (token == null || !_session.isAuthenticated) return false;
    isClaiming.value = true;
    message.value = null;
    try {
      final result = await _repository.claimOrder(
        orderNo: orderNo,
        accessToken: token,
      );
      order.value = result;
      message.value = 'orders.claimed'.tr;
      return true;
    } on ApiException catch (failure) {
      error.value = failure;
      return false;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      return false;
    } finally {
      isClaiming.value = false;
    }
  }
}
