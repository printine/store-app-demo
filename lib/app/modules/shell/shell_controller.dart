import 'dart:async';

import 'package:get/get.dart';

import '../../core/services/cart_service.dart';
import '../../core/services/session_service.dart';

class ShellController extends GetxController {
  ShellController(this._cart, this._session);

  static const int homeTab = 0;
  static const int shopTab = 1;
  static const int bagTab = 2;
  static const int youTab = 3;
  static const int tabCount = 4;

  final CartService _cart;
  final SessionService _session;

  final RxInt currentTab = homeTab.obs;
  final RxInt bagCount = 0.obs;

  Worker? _bagWorker;

  @override
  void onInit() {
    super.onInit();
    _bagWorker = ever<int>(_cart.itemCount, (count) {
      bagCount.value = count;
    });
    bagCount.value = _cart.itemCount.value;
    Future<void>.microtask(() => unawaited(_session.restore()));
  }

  @override
  void onClose() {
    _bagWorker?.dispose();
    super.onClose();
  }

  void selectTab(int index) {
    if (index < 0 || index >= tabCount || index == currentTab.value) return;
    currentTab.value = index;
  }

  void goHome() {
    selectTab(homeTab);
  }
}
