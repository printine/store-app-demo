import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/services/order_access_service.dart';
import '../../data/models/store_order.dart';
import '../../data/repositories/order_repository.dart';

class OrderLookupController extends GetxController {
  OrderLookupController(this._repository, this._access);

  final OrderRepository _repository;
  final OrderAccessService _access;

  final orderNo = TextEditingController();
  final accessToken = TextEditingController();
  final Rxn<ApiException> error = Rxn<ApiException>();
  final RxBool isSubmitting = false.obs;
  final Rxn<StoreOrder> found = Rxn<StoreOrder>();

  Future<bool> find() async {
    error.value = null;
    found.value = null;
    isSubmitting.value = true;
    try {
      final result = await _repository.fetchOrder(
        orderNo.text.trim().toUpperCase(),
        accessToken: accessToken.text.trim(),
      );
      found.value = result;
      _access.remember(result.orderNo, accessToken.text.trim());
      return true;
    } on ApiException catch (failure) {
      error.value = failure;
      return false;
    } catch (_) {
      error.value = const ApiException(ApiFailureKind.unknown);
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  @override
  void onClose() {
    orderNo.dispose();
    accessToken.dispose();
    super.onClose();
  }
}
