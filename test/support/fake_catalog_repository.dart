import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:printine/app/data/models/product_page.dart';
import 'package:printine/app/data/models/category_summary.dart';
import 'package:printine/app/data/models/catalog_summary.dart';
import 'package:printine/app/data/models/collection_summary.dart';
import 'package:printine/app/data/models/product_summary.dart';
import 'package:printine/app/data/models/product_detail.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/data/repositories/catalog_repository.dart';

class FakeCatalogRepository implements CatalogRepository {
  FakeCatalogRepository({
    this.categories = const [],
    this.products = const [],
    this.collections = const [],
  });

  List<CategorySummary> categories;
  List<ProductSummary> products;
  List<CollectionSummary> collections;

  Future<CatalogSummary> Function()? catalogHandler;

  Future<List<CategorySummary>> Function()? categoriesHandler;
  Future<List<ProductSummary>> Function()? productsHandler;
  Future<ProductDetail> Function(String)? detailHandler;
  final detailIds = <String>[];

  final pageQueries = <ProductListQuery>[];
  Future<ProductPage> Function(ProductListQuery)? pageHandler;
  int legacyProductCalls = 0;
  int categoryCalls = 0;
  int productCalls = 0;

  @override
  Future<ProductDetail> fetchProductDetail(String id,
      {CancelToken? cancelToken}) async {
    detailIds.add(id);
    if (detailHandler != null) return detailHandler!(id);
    for (final product in products) {
      if (product.id == id || product.slug == id)
        return product is ProductDetail
            ? product
            : ProductDetail.fromSummary(product);
    }
    throw const ApiException(ApiFailureKind.notFound);
  }

  @override
  Future<CatalogSummary> fetchCatalog({CancelToken? cancelToken}) async {
    final handler = catalogHandler;
    if (handler != null) return handler();
    return CatalogSummary(
      categories: await fetchCategories(cancelToken: cancelToken),
      collections: List<CollectionSummary>.of(collections),
    );
  }

  @override
  Future<List<CategorySummary>> fetchCategories({
    CancelToken? cancelToken,
  }) {
    categoryCalls++;
    final handler = categoriesHandler;
    if (handler != null) return handler();
    return Future.value(List<CategorySummary>.of(categories));
  }

  @override
  Future<ProductPage> fetchProductPage(ProductListQuery query,
      {CancelToken? cancelToken}) async {
    productCalls++;
    pageQueries.add(query);
    if (pageHandler != null) return pageHandler!(query);
    final source = productsHandler != null
        ? await productsHandler!()
        : List<ProductSummary>.of(products);
    final categoryIds = <String>{};
    if (query.categoryId != null) {
      final pending = [query.categoryId!];
      while (pending.isNotEmpty) {
        final id = pending.removeLast();
        if (!categoryIds.add(id)) continue;
        pending
            .addAll(categories.where((c) => c.parentId == id).map((c) => c.id));
      }
    }
    final categoryProducts = categories
        .where((c) => categoryIds.contains(c.id))
        .expand((c) => c.productIds)
        .toSet();
    final collectionProducts = collections
        .where((c) => c.id == query.collectionId)
        .expand((c) => c.productIds)
        .toSet();
    final result = source
        .where((p) =>
            (query.categoryId == null || categoryProducts.contains(p.id)) &&
            (query.collectionId == null || collectionProducts.contains(p.id)) &&
            (query.mode == null || p.mode == query.mode) &&
            (query.minPriceMinor == null ||
                (p.minimumPriceMinor != null &&
                    p.minimumPriceMinor! >= query.minPriceMinor!)) &&
            (query.maxPriceMinor == null ||
                (p.minimumPriceMinor != null &&
                    p.minimumPriceMinor! <= query.maxPriceMinor!)) &&
            (query.search == null ||
                p.title.toLowerCase().contains(query.search!.toLowerCase())))
        .toList();
    if (query.sort == 'price-asc' || query.sort == 'price-desc') {
      final positions = {
        for (var i = 0; i < source.length; i++) source[i].id: i
      };
      result.sort((a, b) {
        var compared =
            (a.minimumPriceMinor ?? 0).compareTo(b.minimumPriceMinor ?? 0);
        if (query.sort == 'price-desc') compared = -compared;
        return compared != 0
            ? compared
            : positions[a.id]!.compareTo(positions[b.id]!);
      });
    }
    final total = result.length;
    final totalPages = (total + query.pageSize - 1) ~/ query.pageSize;
    final offset = math.min(total, (query.page - 1) * query.pageSize);
    return ProductPage(
        products: result.skip(offset).take(query.pageSize).toList(),
        page: query.page,
        pageSize: query.pageSize,
        total: total,
        totalPages: totalPages,
        hasMore: query.page < totalPages);
  }

  @override
  Future<List<ProductSummary>> fetchCartProducts({
    CancelToken? cancelToken,
  }) {
    productCalls++;
    legacyProductCalls++;
    final handler = productsHandler;
    if (handler != null) return handler();
    return Future.value(List<ProductSummary>.of(products));
  }
}
