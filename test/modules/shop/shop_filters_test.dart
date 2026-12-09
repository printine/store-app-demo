import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/data/models/category_summary.dart';
import 'package:printine/app/data/models/collection_summary.dart';
import 'package:printine/app/data/models/product_summary.dart';
import 'package:printine/app/modules/shop/shop_controller.dart';
import 'package:printine/app/modules/shop/shop_filters.dart';

import '../../support/fake_catalog_repository.dart';
import '../../support/fixtures.dart';

const categories = [
  CategorySummary(
      id: 'parent',
      name: 'Parent',
      slug: 'parent',
      parentId: null,
      productCount: 1,
      imageUrl: null),
  CategorySummary(
      id: 'child',
      name: 'Child',
      slug: 'child',
      parentId: 'parent',
      productCount: 1,
      imageUrl: null,
      productIds: ['prd_tote']),
  CategorySummary(
      id: 'mugs',
      name: 'Mugs',
      slug: 'mugs',
      parentId: null,
      productCount: 1,
      imageUrl: null,
      productIds: ['prd_mug']),
];
const collections = [
  CollectionSummary(
      id: 'gifts', name: 'Gifts', slug: 'gifts', productIds: ['prd_mug']),
];

void main() {
  late FakeCatalogRepository repository;
  late ShopController controller;
  setUp(() async {
    repository = FakeCatalogRepository(
      categories: categories,
      collections: collections,
      products: testProducts,
    );
    controller = ShopController(repository);
    await controller.loadInitial();
  });

  List<String> ids() => controller.products.map((p) => p.id).toList();

  test('parent category filters are fetched from the server', () async {
    await controller.selectCategory('parent');
    expect(ids(), ['prd_tote']);
    await controller.selectCategory('mugs');
    expect(ids(), ['prd_mug']);
    await controller.selectCategory(null);
    expect(ids(), ['prd_tote', 'prd_mug']);
  });

  test(
      'category, collection, type and prices intersect using lowest variant price',
      () async {
    await controller.applyFilters(const ShopFilters(
      categoryId: 'mugs',
      collectionId: 'gifts',
      mode: ProductMode.easyCustomize,
      minPriceMinor: 1200,
      maxPriceMinor: 1200,
    ));
    expect(ids(), ['prd_mug']);
    await controller.applyFilters(
        const ShopFilters(collectionId: 'gifts', minPriceMinor: 1201));
    expect(ids(), isEmpty);
    await controller.applyFilters(
        const ShopFilters(collectionId: 'gifts', mode: ProductMode.readyToBuy));
    expect(ids(), isEmpty);
    await controller.clearFilters();
    expect(ids(), ['prd_tote', 'prd_mug']);
  });

  test('price sorting is reversible without mutating original server order',
      () async {
    await controller
        .applyFilters(const ShopFilters(sort: ShopSort.priceAscending));
    expect(ids(), ['prd_mug', 'prd_tote']);
    expect(repository.products, testProducts);
    await controller
        .applyFilters(const ShopFilters(sort: ShopSort.priceDescending));
    expect(ids(), ['prd_tote', 'prd_mug']);
    await controller.applyFilters(const ShopFilters(sort: ShopSort.newest));
    expect(ids(), ['prd_tote', 'prd_mug']);
  });

  test('refresh retains filters and uses fresh taxonomy membership', () async {
    await controller.selectCategory('mugs');
    repository.categories = const [
      CategorySummary(
          id: 'mugs',
          name: 'Mugs',
          slug: 'mugs',
          parentId: null,
          productCount: 1,
          imageUrl: null,
          productIds: ['prd_tote']),
    ];
    expect(await controller.refresh(), isTrue);
    expect(controller.filters.value.categoryId, 'mugs');
    expect(ids(), ['prd_tote']);
  });

  test('taxonomy failure keeps products and last usable filter memberships',
      () async {
    await controller.selectCategory('mugs');
    repository.catalogHandler =
        () => Future.error(const ApiException(ApiFailureKind.network));
    expect(await controller.refresh(), isTrue);
    expect(controller.catalogError.value?.kind, ApiFailureKind.network);
    expect(controller.refreshError.value, isNull);
    expect(ids(), ['prd_mug']);
  });

  test('price presets retain exact cent boundaries', () async {
    await controller
        .applyFilters(ShopFilters(maxPriceMinor: ShopPriceRange.under25.max));
    expect(ids(), ['prd_tote', 'prd_mug']);
    await controller
        .applyFilters(ShopFilters(minPriceMinor: ShopPriceRange.over100.min));
    expect(ids(), isEmpty);
    expect(ShopFilters.parsePrice('24.99'), 2499);
    expect(ShopFilters.parsePrice(' 100.01 '), 10001);
    expect(ShopFilters.parsePrice('0'), 0);
    expect(ShopFilters.parsePrice('0.1'), 10);
    for (final invalid in [
      '-1',
      'NaN',
      'Infinity',
      '1e3',
      '1.001',
      '90071992547409.92'
    ]) {
      expect(ShopFilters.parsePrice(invalid), isNull, reason: invalid);
    }
  });
}
