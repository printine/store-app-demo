import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/data/models/product_summary.dart';
import 'package:printine/app/modules/shop/shop_controller.dart';

import '../../support/fake_catalog_repository.dart';
import '../../support/fixtures.dart';

void main() {
  group('ShopController', () {
    test('distinguishes a successful empty summary from a failure', () async {
      final repository = FakeCatalogRepository();
      final controller = ShopController(repository);

      final success = await controller.loadInitial();

      expect(success, isTrue);
      expect(controller.hasLoaded.value, isTrue);
      expect(controller.products, isEmpty);
      expect(controller.initialError.value, isNull);
      expect(controller.refreshError.value, isNull);
    });

    test('initial failure is retained as a distinct error state', () async {
      final repository = FakeCatalogRepository()
        ..productsHandler = () => Future.error(
              const ApiException(ApiFailureKind.network),
            );
      final controller = ShopController(repository);

      final success = await controller.loadInitial();

      expect(success, isFalse);
      expect(controller.hasLoaded.value, isFalse);
      expect(controller.products, isEmpty);
      expect(controller.initialError.value?.kind, ApiFailureKind.network);
    });

    test('refresh failure keeps earlier content and exposes refresh error',
        () async {
      final repository = FakeCatalogRepository(products: testProducts);
      final controller = ShopController(repository);
      await controller.loadInitial();

      repository.productsHandler = () => Future.error(
            const ApiException(ApiFailureKind.server, statusCode: 503),
          );
      final success = await controller.refresh();

      expect(success, isFalse);
      expect(controller.products, testProducts);
      expect(controller.hasLoaded.value, isTrue);
      expect(controller.refreshError.value?.kind, ApiFailureKind.server);
      expect(controller.initialError.value, isNull);
    });

    test('stale refresh response cannot overwrite the latest response',
        () async {
      final repository = FakeCatalogRepository(products: testProducts);
      final controller = ShopController(repository);
      await controller.loadInitial();

      final oldRequest = Completer<List<ProductSummary>>();
      repository.productsHandler = () => oldRequest.future;
      final oldRefresh = controller.refresh();

      final newRequest = Completer<List<ProductSummary>>();
      repository.productsHandler = () => newRequest.future;
      final newRefresh = controller.refresh();

      newRequest.complete(oneTestProduct);
      expect(await newRefresh, isTrue);
      expect(controller.products.map((product) => product.id), ['prd_tote']);

      oldRequest.complete(testProducts);
      expect(await oldRefresh, isFalse);
      expect(controller.products.map((product) => product.id), ['prd_tote']);
    });
  });
}
