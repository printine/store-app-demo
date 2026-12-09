import 'package:get/get.dart';

import '../../core/services/cart_service.dart';
import '../../core/services/session_service.dart';
import '../../data/repositories/catalog_repository.dart';
import '../home/home_controller.dart';
import '../shop/shop_controller.dart';
import 'shell_controller.dart';

class ShellBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ShellController>(
      () => ShellController(
        Get.find<CartService>(),
        Get.find<SessionService>(),
      ),
    );
    Get.lazyPut<HomeController>(
      () => HomeController(Get.find<CatalogRepository>()),
    );
    Get.lazyPut<ShopController>(
      () => ShopController(Get.find<CatalogRepository>()),
    );
  }
}
