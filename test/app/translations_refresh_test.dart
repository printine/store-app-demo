import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/core/services/cart_service.dart';
import 'package:printine/app/modules/product/product_controller.dart';
import 'package:printine/app/routes/app_routes.dart';
import 'package:printine/app/translations/app_translations.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

void main() {
  tearDown(Get.reset);

  testWidgets(
      'root rebuild refreshes new translations without resetting route, quantity or bag',
      (tester) async {
    final dependencies = await createTestDependencies(
        repository: FakeCatalogRepository(products: oneTestProduct));
    await tester.pumpWidget(PrintineApp(dependencies: dependencies));
    await tester.pumpAndSettle();
    final product = oneTestProduct.single;
    Get.toNamed(AppRoutes.productFor(product.id));
    await tester.pumpAndSettle();
    final controller = Get.find<ProductController>()..setQuantity(3);
    final cart = Get.find<CartService>();
    await cart.add(product, product.variants.first, 2);
    await tester.pumpAndSettle();

    // Model a process started before bag.added existed in the translation map.
    Get.addTranslations(AppTranslations().keys.map((locale, messages) =>
        MapEntry(
            locale, Map<String, String>.of(messages)..remove('bag.added'))));
    expect('bag.added'.tr, 'bag.added');
    await tester.pumpWidget(PrintineApp(dependencies: dependencies));
    await tester.pumpAndSettle();

    expect('bag.added'.tr, 'Added to bag');
    expect(Get.translations['zh_CN']?['bag.added'], '已加入购物车');
    expect(Get.currentRoute, AppRoutes.productFor(product.id));
    expect(identical(Get.find<ProductController>(), controller), true);
    expect(controller.quantity.value, 3);
    expect(cart.itemCount.value, 2);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
