import 'dart:async';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/models/load_phase.dart';
import 'package:printine/app/modules/home/home_controller.dart';
import 'package:printine/app/shared/widgets/foundation/app_refresh_view.dart';
import 'package:printine/app/data/models/category_summary.dart';
import 'package:printine/app/data/models/product_summary.dart';
import 'package:printine/app/modules/home/home_category_skeleton.dart';
import 'package:printine/app/shared/widgets/commerce/product_card_skeleton.dart';
import 'package:printine/app/modules/shop/shop_controller.dart';
import 'package:printine/app/modules/shop/shop_filters.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

void main() {
  tearDown(Get.reset);

  Future<FakeCatalogRepository> pumpHome(WidgetTester tester,
      {FakeCatalogRepository? source,
      bool settle = true,
      double textScale = 1}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);
    final repository = source ??
        FakeCatalogRepository(
          categories: const [
            CategorySummary(
              id: 'cat_mugs',
              name: 'Mugs',
              slug: 'mugs',
              parentId: null,
              productCount: 1,
              imageUrl: null,
              productIds: ['prd_mug'],
            ),
          ],
          products: testProducts,
        );
    final dependencies = await createTestDependencies(repository: repository);
    await tester.pumpWidget(PrintineApp(dependencies: dependencies));
    if (settle)
      await tester.pumpAndSettle();
    else
      await tester.pump();
    return repository;
  }

  testWidgets(
      'home keeps its static heading and replaces only the completed skeleton region',
      (tester) async {
    final categories = Completer<List<CategorySummary>>();
    final products = Completer<List<ProductSummary>>();
    final repository = FakeCatalogRepository();
    repository.categoriesHandler = () => categories.future;
    repository.productsHandler = () => products.future;
    await pumpHome(tester, source: repository, settle: false);
    expect(find.byKey(const ValueKey('home-hero')), findsOneWidget);
    await tester.scrollUntilVisible(find.byType(HomeCategorySkeleton), 200,
        scrollable: find
            .descendant(
                of: find.byKey(const PageStorageKey('home-scroll')),
                matching: find.byType(Scrollable))
            .first);
    expect(find.byType(HomeCategorySkeleton), findsOneWidget);
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('home-product-skeleton-0')), 200,
        scrollable: find
            .descendant(
                of: find.byKey(const PageStorageKey('home-scroll')),
                matching: find.byType(Scrollable))
            .first);
    expect(find.byType(ProductCardSkeleton), findsNWidgets(2));
    products.complete(testProducts);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(Get.find<HomeController>().categoryPhase.value, LoadPhase.loading);
    expect(find.byType(ProductCardSkeleton), findsNothing);
    expect(find.byKey(const ValueKey('home-product-prd_tote')), findsOneWidget);
    categories.complete(testCategories);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('home-category-rail')), -200,
        scrollable: find
            .descendant(
                of: find.byKey(const PageStorageKey('home-scroll')),
                matching: find.byType(Scrollable))
            .first);
    expect(find.byType(HomeCategorySkeleton), findsNothing);
    expect(find.byKey(const ValueKey('home-category-rail')), findsOneWidget);
  });

  for (final failed in ['categories', 'products']) {
    testWidgets('home $failed retry button requests only the failed region',
        (tester) async {
      final repository = FakeCatalogRepository(
          categories: testCategories, products: testProducts);
      if (failed == 'categories')
        repository.categoriesHandler =
            () => Future.error(const ApiException(ApiFailureKind.network));
      else
        repository.productsHandler =
            () => Future.error(const ApiException(ApiFailureKind.network));
      await pumpHome(tester,
          source: repository, textScale: failed == 'products' ? 2 : 1);
      final categoriesBefore = repository.categoryCalls;
      final productsBefore = repository.productCalls;
      repository.categoriesHandler = null;
      repository.productsHandler = null;
      final retry = find.byKey(ValueKey('home-$failed-retry'));
      await tester.scrollUntilVisible(retry, 200,
          scrollable: find
              .descendant(
                  of: find.byKey(const PageStorageKey('home-scroll')),
                  matching: find.byType(Scrollable))
              .first);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(repository.categoryCalls,
          categoriesBefore + (failed == 'categories' ? 1 : 0));
      expect(repository.productCalls,
          productsBefore + (failed == 'products' ? 1 : 0));
      expect(retry, findsNothing);
    });
  }

  testWidgets(
      'pulling home reloads categories and products once and keeps filters',
      (tester) async {
    final repository = await pumpHome(tester);
    final shop = Get.find<ShopController>();
    const selection = ShopFilters(mode: ProductMode.fullCustom);
    await shop.applyFilters(selection);
    final categoryCalls = repository.categoryCalls;
    final productCalls = repository.productCalls;
    repository.categories = const [
      CategorySummary(
          id: 'cat_new',
          name: 'New canvas',
          slug: 'new',
          parentId: null,
          productCount: 1,
          imageUrl: null,
          productIds: ['prd_tote']),
    ];
    repository.products = oneTestProduct;

    await tester.drag(
        find.byKey(const PageStorageKey('home-scroll')), const Offset(0, 320));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(repository.categoryCalls, categoryCalls + 1);
    expect(repository.productCalls, productCalls + 1);
    expect(Get.find<HomeController>().categories.single.id, 'cat_new');
    expect(Get.find<HomeController>().products.map((p) => p.id), ['prd_tote']);
    expect(shop.products, isEmpty);
    expect(repository.pageQueries.last.pageSize, 2);
    expect(repository.pageQueries.last.mode, isNull);
    expect(shop.filters.value, same(selection));
    final category = find.byKey(const ValueKey('home-category-cat_new'));
    await tester.scrollUntilVisible(category, 200,
        scrollable: find
            .descendant(
                of: find.byKey(const PageStorageKey('home-scroll')),
                matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    expect(find.text('New canvas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final failedPart in ['products', 'catalog']) {
    testWidgets('home refresh reports $failedPart failure and retains content',
        (tester) async {
      final repository = await pumpHome(tester);
      final home = Get.find<HomeController>();
      final previousCategories = home.categories.toList();
      final previousProducts = home.products.toList();
      if (failedPart == 'products') {
        repository.productsHandler =
            () => Future.error(const ApiException(ApiFailureKind.network));
      } else {
        repository.categoriesHandler =
            () => Future.error(const ApiException(ApiFailureKind.network));
      }
      final refresh = tester.widget<AppRefreshView>(find.ancestor(
          of: find.byKey(const PageStorageKey('home-scroll')),
          matching: find.byType(AppRefreshView)));
      expect(await refresh.onRefresh(), IndicatorResult.fail);
      await tester.pumpAndSettle();
      expect(home.categories, previousCategories);
      expect(home.products, previousProducts);
      expect(tester.takeException(), isNull);
    });
  }

  Future<void> tapVisible(WidgetTester tester, String key) async {
    final target = find.byKey(ValueKey(key));
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const PageStorageKey('home-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('home category opens its products without stale shop refinements',
      (tester) async {
    await pumpHome(tester);
    expect(find.text('Fresh finds.'), findsNothing);
    expect(find.byKey(const ValueKey('home-fresh-products')), findsNothing);
    final category = find.byKey(const ValueKey('home-category-cat_mugs'));
    await tester.scrollUntilVisible(category, 200,
        scrollable: find
            .descendant(
                of: find.byKey(const PageStorageKey('home-scroll')),
                matching: find.byType(Scrollable))
            .first);
    await tester.pumpAndSettle();
    expect(find.descendant(of: category, matching: find.byType(Icon)),
        findsNothing);
    expect(find.descendant(of: category, matching: find.text('M')),
        findsOneWidget);
    final shop = Get.find<ShopController>();
    shop.applyFilters(const ShopFilters(mode: ProductMode.readyToBuy));
    await tapVisible(tester, 'home-category-cat_mugs');
    expect(shop.filters.value.categoryId, 'cat_mugs');
    expect(shop.filters.value.mode, isNull);
    expect(find.text('A Little Moment Mug'), findsOneWidget);
    expect(find.text('Everyday Canvas Tote'), findsNothing);
  });

  testWidgets(
      'original collection and recommendation links open the full catalog',
      (tester) async {
    await pumpHome(tester);
    await tapVisible(tester, 'home-shop-ready');
    final shop = Get.find<ShopController>();
    expect(shop.filters.value.mode, isNull);
    expect(find.text('Everyday Canvas Tote'), findsOneWidget);
    expect(find.text('A Little Moment Mug'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('shell-tab-home')));
    await tester.pumpAndSettle();
    await tapVisible(tester, 'home-view-all-products');
    expect(shop.filters.value.activeCount, 0);
    expect(find.text('Everyday Canvas Tote'), findsOneWidget);
    expect(find.text('A Little Moment Mug'), findsOneWidget);
  });
}
