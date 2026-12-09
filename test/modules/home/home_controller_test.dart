import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/models/load_phase.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/data/models/category_summary.dart';
import 'package:printine/app/data/models/product_summary.dart';
import 'package:printine/app/modules/home/home_controller.dart';
import '../../support/fake_catalog_repository.dart';
import '../../support/fixtures.dart';

void main() {
  late FakeCatalogRepository repository;
  late HomeController controller;
  setUp(() {
    repository = FakeCatalogRepository(
        categories: testCategories, products: testProducts);
    controller = HomeController(repository);
  });
  tearDown(() => controller.onClose());

  for (final first in ['categories', 'products']) {
    test('$first are displayed without waiting for the other request',
        () async {
      final categories = Completer<List<CategorySummary>>();
      final products = Completer<List<ProductSummary>>();
      repository.categoriesHandler = () => categories.future;
      repository.productsHandler = () => products.future;
      final loading = controller.load();
      if (first == 'categories')
        categories.complete(testCategories);
      else
        products.complete(testProducts);
      await Future<void>.delayed(Duration.zero);
      expect(controller.categoryPhase.value,
          first == 'categories' ? LoadPhase.ready : LoadPhase.loading);
      expect(controller.productPhase.value,
          first == 'products' ? LoadPhase.ready : LoadPhase.loading);
      if (first == 'categories')
        products.complete(testProducts);
      else
        categories.complete(testCategories);
      expect(await loading, isTrue);
    });
  }

  for (final failed in ['categories', 'products']) {
    test('$failed failure and retry do not block or reload the other region',
        () async {
      if (failed == 'categories')
        repository.categoriesHandler =
            () => Future.error(const ApiException(ApiFailureKind.network));
      else
        repository.productsHandler =
            () => Future.error(const ApiException(ApiFailureKind.network));
      expect(await controller.load(), isFalse);
      expect(controller.categoryPhase.value,
          failed == 'categories' ? LoadPhase.error : LoadPhase.ready);
      expect(controller.productPhase.value,
          failed == 'products' ? LoadPhase.error : LoadPhase.ready);
      final categoryCalls = repository.categoryCalls;
      final productCalls = repository.productCalls;
      repository.categoriesHandler = null;
      repository.productsHandler = null;
      if (failed == 'categories') {
        expect(await controller.loadCategories(), isTrue);
        expect(repository.productCalls, productCalls);
        expect(repository.categoryCalls, categoryCalls + 1);
      } else {
        expect(await controller.loadProducts(), isTrue);
        expect(repository.categoryCalls, categoryCalls);
        expect(repository.productCalls, productCalls + 1);
      }
    });
  }

  test(
      'refresh retains failed-region content while independently updating a successful region',
      () async {
    await controller.load();
    repository.categories = [testCategories.last];
    repository.productsHandler =
        () => Future.error(const ApiException(ApiFailureKind.network));
    expect(await controller.refresh(), isFalse);
    expect(
        controller.categories, isEmpty); // The supplied child is not top-level.
    expect(controller.categoryPhase.value, LoadPhase.empty);
    expect(controller.categoryError.value, isNull);
    expect(controller.products, testProducts);
    expect(controller.productPhase.value, LoadPhase.ready);
    expect(controller.productError.value?.kind, ApiFailureKind.network);
    final categoryCalls = repository.categoryCalls;
    repository.productsHandler = null;
    repository.products = oneTestProduct;
    expect(await controller.loadProducts(), isTrue);
    expect(repository.categoryCalls, categoryCalls);
    expect(controller.products, oneTestProduct);
  });

  test(
      'category retry supersedes only its own old response, leaving products in flight',
      () async {
    final categories = Completer<List<CategorySummary>>();
    final products = Completer<List<ProductSummary>>();
    repository.categoriesHandler = () => categories.future;
    repository.productsHandler = () => products.future;
    final loading = controller.load();
    repository.categoriesHandler = null;
    await controller.loadCategories();
    expect(controller.productPhase.value, LoadPhase.loading);
    expect(repository.productCalls, 1);
    categories.complete([]);
    products.complete(testProducts);
    expect(await loading, isFalse);
    expect(controller.categories.length, 2);
    expect(controller.products, testProducts);
  });

  test('an older product response cannot overwrite a later product retry',
      () async {
    final old = Completer<List<ProductSummary>>();
    repository.productsHandler = () => old.future;
    final first = controller.loadProducts();
    repository.productsHandler = null;
    repository.products = oneTestProduct;
    expect(await controller.loadProducts(), isTrue);
    old.complete(testProducts);
    expect(await first, isFalse);
    expect(controller.products, oneTestProduct);
  });

  test('empty sections remain distinguishable from a failed request', () async {
    repository.categories = [];
    repository.products = [];
    expect(await controller.load(), isTrue);
    expect(controller.categoryPhase.value, LoadPhase.empty);
    expect(controller.productPhase.value, LoadPhase.empty);
    repository.categoriesHandler =
        () => Future.error(const ApiException(ApiFailureKind.network));
    expect(await controller.refresh(), isFalse);
    expect(controller.categoryPhase.value, LoadPhase.empty);
    expect(controller.categoryError.value?.kind, ApiFailureKind.network);
    expect(controller.productError.value, isNull);
  });
}
