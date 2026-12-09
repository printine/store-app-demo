import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/core/config/app_config.dart';
import 'package:printine/app/core/network/api_client.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/services/cart_service.dart';
import 'package:printine/app/data/models/cart_line.dart';
import 'package:printine/app/data/models/product_summary.dart';
import 'package:printine/app/modules/customization/pod_editor.dart';
import 'package:printine/app/modules/customization/pod_editor_loading.dart';
import 'package:printine/app/modules/product/product_controller.dart';
import 'package:printine/app/modules/shell/shell_controller.dart';
import 'package:printine/app/routes/app_routes.dart';
import 'package:printine/app/shared/widgets/commerce/bag_shortcut.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fake_repositories.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

// Keep the editor pending: these tests exercise the page's save-result boundary
// and navigation, without starting a WebView or calling any online endpoint.
class PendingEditorApi extends ApiClient {
  PendingEditorApi()
      : super(
            config:
                AppConfig(apiOrigin: Uri.parse('https://test.printine.dev')));
  final pending = Completer<Map<String, dynamic>>();
  @override
  Future<Map<String, dynamic>> getJson(String path,
          {Map<String, dynamic>? queryParameters, CancelToken? cancelToken}) =>
      pending.future;
  @override
  Future<Map<String, dynamic>> postJson(String path,
          {Object? data,
          Map<String, dynamic>? queryParameters,
          CancelToken? cancelToken}) =>
      pending.future;
}

class FailingCart extends FakeCartRepository {
  @override
  Future<List<CartLine>> add(CartLine line,
          {required String mutationId, bool incrementExisting = true}) async =>
      throw const ApiException(ApiFailureKind.network);
}

const full = ProductSummary(
    id: 'full',
    slug: 'full',
    title: 'Custom tote',
    imageUrl: null,
    mode: ProductMode.fullCustom,
    variants: [
      ProductVariantSummary(id: 'sku', title: 'One', priceCents: 1800)
    ]);

void main() {
  tearDown(Get.reset);
  final shortcut = find.byKey(const ValueKey('product-bag-shortcut'));

  Future<void> mount(WidgetTester tester, ProductSummary product,
      {bool authenticated = false, FakeCartRepository? cartRepository}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dependencies = await createTestDependencies(
        repository: FakeCatalogRepository(products: [product]),
        accountRepository: FakeAccountRepository(authenticated: authenticated),
        cartRepository: cartRepository);
    await tester.pumpWidget(PrintineApp(dependencies: dependencies));
    await tester.pumpAndSettle();
    final api = PendingEditorApi();
    Get.replace<ApiClient>(api);
    addTearDown(() async {
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpWidget(const SizedBox());
      if (!api.pending.isCompleted) api.pending.complete({});
      await tester.pumpAndSettle();
    });
    Get.find<ShellController>().selectTab(ShellController.shopTab);
    Get.toNamed(AppRoutes.productFor(product.id));
    await tester.pumpAndSettle();
  }

  Future<void> finishToast(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  void expectDetail(WidgetTester tester, ProductSummary product, int quantity) {
    expect(Get.currentRoute, AppRoutes.productFor(product.id));
    expect(
        Get.find<ShellController>().currentTab.value, ShellController.shopTab);
    expect(tester.widget<BagShortcut>(shortcut).count, quantity);
    expect(Get.find<CartService>().itemCount.value, quantity);
  }

  Future<bool> addDesign(ProductSummary product, int quantity) =>
      Get.find<CartService>().addDesign(
          product,
          CartLine(
              id: 'guest_design',
              productId: product.id,
              variantId: product.variants.first.id,
              quantity: quantity,
              personalizationMode: product.mode == ProductMode.fullCustom
                  ? 'full_custom'
                  : 'easy_customize',
              designSessionId: 'ec_00000000-0000-4000-8000-000000000001',
              designReference: '1'),
          mutationId: 'cm_test');

  for (final authenticated in [false, true]) {
    testWidgets(
        'ready product stays on detail and updates header quantity (signed in: $authenticated)',
        (tester) async {
      final product = testProducts.first;
      await mount(tester, product, authenticated: authenticated);
      Get.find<ProductController>().setQuantity(3);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to bag'));
      await tester.pumpAndSettle();
      expectDetail(tester, product, 3);
      expect(find.text('Added to bag'), findsOneWidget);
      await tester.tap(find.text('Add to bag'));
      await tester.pumpAndSettle();
      expectDetail(tester, product, 6);
      await finishToast(tester);
      await tester.tap(shortcut);
      await tester.pumpAndSettle();
      expect(Get.currentRoute, AppRoutes.main);
      expect(
          Get.find<ShellController>().currentTab.value, ShellController.bagTab);
    });
  }

  for (final saved in [false, true]) {
    testWidgets(
        'closing full editor returns to detail without changing tabs (saved: $saved)',
        (tester) async {
      await mount(tester, full);
      await tester.tap(find.text('Customize'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(PodEditorPage), findsOneWidget);
      expect(find.byType(PodEditorLoading), findsOneWidget,
          reason:
              'SDK loading visuals start while the draft request is pending');
      if (saved) expect(await addDesign(full, 2), true);
      Get.back<bool>(result: saved);
      await tester.pumpAndSettle();
      expectDetail(tester, full, saved ? 2 : 0);
      expect(find.text('Added to bag'), saved ? findsOneWidget : findsNothing);
      await finishToast(tester);
    });
  }

  testWidgets('failed add stays on detail and leaves header count unchanged',
      (tester) async {
    final product = testProducts.first;
    await mount(tester, product,
        authenticated: true, cartRepository: FailingCart());
    await tester.tap(find.text('Add to bag'));
    await tester.pumpAndSettle();
    expectDetail(tester, product, 0);
    expect(find.text('Added to bag'), findsNothing);
    expect(find.text('bag.syncFailed'.tr), findsOneWidget);
    await finishToast(tester);
  });
}
