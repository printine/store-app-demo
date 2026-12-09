import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/data/models/product_page.dart';
import 'package:printine/app/data/models/product_summary.dart';
import 'package:printine/app/modules/shop/shop_controller.dart';
import 'package:printine/app/modules/shop/shop_filters.dart';
import '../../support/fake_catalog_repository.dart';

ProductSummary item(int id) => ProductSummary(
        id: 'p$id',
        slug: 'p$id',
        title: 'Product $id',
        imageUrl: null,
        mode: ProductMode.standard,
        variants: [
          ProductVariantSummary(id: 'v$id', title: 'One', priceCents: id * 100)
        ]);

ProductPage page(List<ProductSummary> items, int number, int total) =>
    ProductPage(
        products: items,
        page: number,
        pageSize: 2,
        total: total,
        totalPages: (total + 1) ~/ 2,
        hasMore: number < (total + 1) ~/ 2);

void main() {
  late FakeCatalogRepository repository;
  late ShopController controller;
  setUp(() {
    repository = FakeCatalogRepository(products: List.generate(5, item));
    controller = ShopController(repository, pageSize: 2);
  });
  tearDown(() => controller.onClose());

  test('appends pages and never requests after hasMore becomes false',
      () async {
    await controller.loadInitial();
    expect(controller.products.map((p) => p.id), ['p0', 'p1']);
    await controller.loadMore();
    expect(controller.products.map((p) => p.id), ['p0', 'p1', 'p2', 'p3']);
    await controller.loadMore();
    expect(controller.products.length, 5);
    expect(controller.hasMore.value, isFalse);
    await controller.loadMore();
    expect(repository.pageQueries.map((q) => q.page), [1, 2, 3]);
    expect(repository.legacyProductCalls, 0);
  });

  test('load-more failure retains rows and retries the same page', () async {
    await controller.loadInitial();
    repository.pageHandler =
        (_) => Future.error(const ApiException(ApiFailureKind.network));
    expect(await controller.loadMore(), isFalse);
    expect(controller.currentPage, 1);
    expect(controller.products.length, 2);
    expect(controller.hasMore.value, isTrue);
    expect(controller.loadMoreError.value?.kind, ApiFailureKind.network);
    repository.pageHandler = null;
    expect(await controller.loadMore(), isTrue);
    expect(repository.pageQueries.map((q) => q.page), [1, 2, 2]);
    expect(controller.loadMoreError.value, isNull);
  });

  test('concurrent load-more gestures issue only one request', () async {
    await controller.loadInitial();
    final pending = Completer<ProductPage>();
    repository.pageHandler = (_) => pending.future;
    final first = controller.loadMore();
    expect(await controller.loadMore(), isFalse);
    expect(repository.pageQueries.length, 2);
    pending.complete(page([item(2), item(3)], 2, 5));
    expect(await first, isTrue);
  });

  test('changing filters resets the page and ignores an old load-more response',
      () async {
    await controller.loadInitial();
    final pending = Completer<ProductPage>();
    repository.pageHandler = (q) =>
        q.page == 2 ? pending.future : Future.value(page([item(9)], 1, 1));
    final oldLoad = controller.loadMore();
    await controller.applyFilters(const ShopFilters(categoryId: 'new'));
    expect(controller.currentPage, 1);
    expect(controller.hasMore.value, isFalse);
    pending.complete(page([item(2), item(3)], 2, 5));
    expect(await oldLoad, isFalse);
    expect(controller.products.map((p) => p.id), ['p9']);
    expect(repository.pageQueries.last.categoryId, 'new');
    expect(controller.isLoadingMore.value, isFalse);
  });

  test('refresh discards an older page request and returns to page one',
      () async {
    await controller.loadInitial();
    await controller.loadMore();
    final pending = Completer<ProductPage>();
    repository.pageHandler = (q) => q.page == 3
        ? pending.future
        : Future.value(page([item(8), item(9)], 1, 5));
    final oldLoad = controller.loadMore();
    expect(await controller.refresh(), isTrue);
    pending.complete(page([item(4)], 3, 5));
    expect(await oldLoad, isFalse);
    expect(controller.currentPage, 1);
    expect(controller.products.map((p) => p.id), ['p8', 'p9']);
    expect(controller.hasMore.value, isTrue);
  });

  test('failed refresh preserves the next-page cursor of the existing list',
      () async {
    await controller.loadInitial();
    await controller.loadMore();
    repository.pageHandler =
        (_) => Future.error(const ApiException(ApiFailureKind.network));
    expect(await controller.refresh(), isFalse);
    expect(controller.currentPage, 2);
    expect(controller.products.length, 4);
    repository.pageHandler = null;
    await controller.loadMore();
    expect(repository.pageQueries.last.page, 3);
    expect(controller.products.length, 5);
  });

  test('shifted page boundaries do not duplicate an already displayed product',
      () async {
    await controller.loadInitial();
    repository.pageHandler = (_) async => page([item(1), item(2)], 2, 5);
    await controller.loadMore();
    expect(controller.currentPage, 2);
    expect(controller.products.map((p) => p.id), ['p0', 'p1', 'p2']);
  });

  test(
      'server filter results and order are used without filtering the current page locally',
      () async {
    repository.pageHandler = (_) async => page([item(9), item(0)], 1, 2);
    await controller.applyFilters(const ShopFilters(
        categoryId: 'not-in-cached-directory', sort: ShopSort.priceAscending));
    expect(controller.products.map((p) => p.id), ['p9', 'p0']);
    expect(repository.pageQueries.single.sort, 'price-asc');
    expect(repository.pageQueries.single.categoryId, 'not-in-cached-directory');
  });
}
