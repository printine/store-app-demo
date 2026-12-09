import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/data/models/category_summary.dart';
import 'package:printine/app/data/models/collection_summary.dart';
import 'package:printine/app/data/models/product_summary.dart';
import 'package:printine/app/data/repositories/catalog_repository.dart';
import 'package:printine/app/shared/widgets/commerce/product_card.dart';
import 'package:printine/app/modules/shop/shop_controller.dart';
import 'package:printine/app/modules/shop/shop_filter_sheet.dart';
import 'package:printine/app/modules/shop/shop_filters.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

void main() {
  tearDown(Get.reset);

  Future<void> pumpShop(WidgetTester tester,
      {Size size = const Size(390, 844),
      double textScale = 1,
      List<ProductSummary> products = testProducts}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final dependencies = await createTestDependencies(
        repository: FakeCatalogRepository(
      products: products,
      categories: const [
        CategorySummary(
            id: 'mugs',
            name: 'Mugs',
            slug: 'mugs',
            parentId: null,
            productCount: 1,
            imageUrl: null,
            productIds: ['prd_mug']),
      ],
      collections: const [
        CollectionSummary(
            id: 'gifts', name: 'Gifts', slug: 'gifts', productIds: ['prd_mug']),
      ],
    ));
    await tester.pumpWidget(PrintineApp(dependencies: dependencies));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('shell-tab-shop')));
    await tester.pumpAndSettle();
  }

  Future<void> openFilters(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const ValueKey('shop-open-filters')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('shop-open-filters')));
    await tester.pumpAndSettle();
  }

  Future<void> applyFilters(WidgetTester tester) async {
    final apply = find.byKey(const ValueKey('shop-filters-apply'));
    await tester.ensureVisible(apply);
    await tester.pumpAndSettle();
    await tester.tap(apply);
    await tester.pumpAndSettle();
  }

  Finder priceField(String suffix) => find.descendant(
        of: find.byKey(ValueKey('shop-filter-$suffix-price')),
        matching: find.byType(TextFormField),
      );

  testWidgets(
      'shop builds visible cards lazily and pulling up appends the next page',
      (tester) async {
    final products = List.generate(
        40,
        (i) => ProductSummary(
                id: 'paged-$i',
                slug: 'paged-$i',
                title: 'Paged product $i',
                imageUrl: null,
                mode: ProductMode.standard,
                variants: [
                  ProductVariantSummary(
                      id: 'v$i', title: 'One', priceCents: 1000 + i)
                ]));
    await pumpShop(tester, products: products);
    final shop = Get.find<ShopController>();
    final repository = Get.find<CatalogRepository>() as FakeCatalogRepository;
    expect(shop.products.length, 24);
    expect(find.byType(ProductCard).evaluate().length, lessThan(24));
    final scrollable = find
        .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(find.text('Paged product 23'), 500,
        scrollable: scrollable);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -320));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(shop.products.length, 40);
    expect(shop.currentPage, 2);
    expect(shop.hasMore.value, isFalse);
    expect(
        repository.pageQueries
            .where((q) => q.pageSize == 24)
            .map((q) => q.page),
        [1, 2]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('category selection works and cancel discards sheet edits',
      (tester) async {
    await pumpShop(tester);
    await tester.tap(find.byKey(const ValueKey('shop-category-mugs')));
    await tester.pumpAndSettle();
    expect(find.text('A Little Moment Mug'), findsOneWidget);
    expect(find.text('Everyday Canvas Tote'), findsNothing);

    await openFilters(tester);
    expect(find.byKey(const ValueKey('shop-filter-category')), findsNothing);
    expect(find.byKey(const ValueKey('shop-filter-collection')), findsNothing);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('shop-filters-reset'))).dy,
      greaterThanOrEqualTo(tester
          .getBottomLeft(find.byKey(const ValueKey('shop-filters-apply')))
          .dy),
    );
    await tester.tap(find.byKey(const ValueKey('shop-filter-type-readyToBuy')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('shop-filters-close')));
    await tester.pumpAndSettle();
    expect(Get.find<ShopController>().filters.value.mode, isNull);
    expect(Get.find<ShopController>().filters.value.categoryId, 'mugs');

    await tester.tap(find.byKey(const ValueKey('shell-tab-bag')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('shell-tab-shop')));
    await tester.pumpAndSettle();
    expect(find.text('A Little Moment Mug'), findsOneWidget);
    expect(find.text('Everyday Canvas Tote'), findsNothing);
  });

  testWidgets(
      'custom price validation, application and clear work through the sheet',
      (tester) async {
    await pumpShop(tester);
    await openFilters(tester);
    await tester.ensureVisible(priceField('min'));
    await tester.enterText(priceField('min'), '19');
    await tester.enterText(priceField('max'), '18');
    await applyFilters(tester);
    expect(find.byType(ShopFilterSheet), findsOneWidget);
    expect(find.textContaining('Minimum must not exceed maximum.'),
        findsOneWidget);
    expect(Get.find<ShopController>().filters.value.activeCount, 0);

    await tester.ensureVisible(priceField('min'));
    await tester.enterText(priceField('min'), '18');
    await applyFilters(tester);
    expect(find.byType(ShopFilterSheet), findsNothing);
    expect(find.text('Everyday Canvas Tote'), findsOneWidget);
    expect(find.text('A Little Moment Mug'), findsNothing);
    await openFilters(tester);
    await tester.tap(find.byKey(const ValueKey('shop-filters-reset')));
    await applyFilters(tester);
    expect(find.text('Everyday Canvas Tote'), findsOneWidget);
    expect(find.text('A Little Moment Mug'), findsOneWidget);
  });

  testWidgets('narrow large-text filter sheet stays usable with keyboard',
      (tester) async {
    await pumpShop(tester, size: const Size(320, 568), textScale: 2);
    await openFilters(tester);
    expect(tester.takeException(), isNull);
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(priceField('min'));
    await tester.enterText(priceField('min'), '18');
    await applyFilters(tester);
    expect(tester.takeException(), isNull);
    expect(Get.find<ShopController>().filters.value.minPriceMinor, 1800);
  });

  testWidgets('shop heading, filters and products scroll together as in ui-v1',
      (tester) async {
    final products = List.generate(
        12,
        (index) => ProductSummary(
              id: 'prd_$index',
              slug: 'product-$index',
              title: 'Product $index',
              imageUrl: null,
              mode: ProductMode.standard,
              variants: testProducts.first.variants,
            ));
    await pumpShop(tester, products: products);
    final heading = find.byKey(const ValueKey('shop-heading'));
    final category = find.byKey(const ValueKey('shop-category-all'));
    final filters = find.byKey(const ValueKey('shop-open-filters'));
    final positions =
        [heading, category, filters].map(tester.getTopLeft).toList();
    final productBefore = tester.getTopLeft(find.text('Product 0'));
    expect(find.text('12 products'), findsNothing);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -80));
    await tester.pumpAndSettle();

    final after = [heading, category, filters].map(tester.getTopLeft).toList();
    for (var i = 0; i < positions.length; i++) {
      expect(after[i].dy, lessThan(positions[i].dy));
    }
    expect(tester.getTopLeft(find.text('Product 0')).dy,
        lessThan(productBefore.dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('inline type and sort choices can be applied and cleared',
      (tester) async {
    await pumpShop(tester);
    await openFilters(tester);
    expect(find.byType(DropdownButtonFormField<ProductMode>), findsNothing);
    expect(find.byType(DropdownButtonFormField<ShopSort>), findsNothing);
    await tester.tap(find.byKey(const ValueKey('shop-filter-type-readyToBuy')));
    final sort = find.byKey(const ValueKey('shop-filter-sort-priceDescending'));
    await tester.ensureVisible(sort);
    await tester.tap(sort);
    await applyFilters(tester);
    final controller = Get.find<ShopController>();
    expect(controller.filters.value.mode, ProductMode.readyToBuy);
    expect(controller.filters.value.sort, ShopSort.priceDescending);
    expect(find.text('A Little Moment Mug'), findsNothing);

    await openFilters(tester);
    await tester.tap(find.byKey(const ValueKey('shop-filters-reset')));
    await applyFilters(tester);
    expect(controller.filters.value.mode, isNull);
    expect(controller.filters.value.sort, ShopSort.featured);
    expect(find.text('A Little Moment Mug'), findsOneWidget);
  });

  testWidgets('filter option rows each scroll horizontally', (tester) async {
    await pumpShop(tester);
    await openFilters(tester);
    for (final name in ['types', 'prices', 'sorts']) {
      final row = find.byKey(ValueKey('shop-filter-$name-row'));
      await tester.ensureVisible(row);
      final scrollable = tester.state<ScrollableState>(find.descendant(
        of: row,
        matching: find.byType(Scrollable),
      ));
      final before = scrollable.position.pixels;
      final top = tester.getTopLeft(row).dy;
      await tester.drag(row, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, greaterThan(before), reason: name);
      expect(tester.getTopLeft(row).dy, top);
    }
    expect(tester.takeException(), isNull);
  });
}
