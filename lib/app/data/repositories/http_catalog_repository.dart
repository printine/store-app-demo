import 'package:dio/dio.dart';

import '../../core/config/api_endpoints.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/category_summary.dart';
import '../models/catalog_summary.dart';
import '../models/collection_summary.dart';
import '../models/product_summary.dart';
import '../models/product_detail.dart';
import '../models/product_page.dart';
import 'catalog_repository.dart';

class HttpCatalogRepository implements CatalogRepository {
  HttpCatalogRepository({
    required ApiClient apiClient,
    required Uri apiOrigin,
  })  : _apiClient = apiClient,
        _apiOrigin = apiOrigin;

  final ApiClient _apiClient;
  final Uri _apiOrigin;

  @override
  Future<List<CategorySummary>> fetchCategories({
    CancelToken? cancelToken,
  }) async =>
      (await fetchCatalog(cancelToken: cancelToken)).categories;

  @override
  Future<CatalogSummary> fetchCatalog({
    CancelToken? cancelToken,
  }) async {
    final json = await _apiClient.getJson(
      ApiEndpoints.catalog,
      cancelToken: cancelToken,
    );
    final raw = json['categories'];
    if (raw is! List) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }

    final categories = <CategorySummary>[];
    for (final item in raw) {
      final parsed = CategorySummary.tryParse(
        item,
        resolveImage: _resolveImageUrl,
      );
      if (parsed != null) categories.add(parsed);
    }
    if (raw.isNotEmpty && categories.isEmpty) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    final rawCollections = json['collections'];
    if (rawCollections is! List) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    final collections = rawCollections
        .map(CollectionSummary.tryParse)
        .whereType<CollectionSummary>()
        .toList();
    if (rawCollections.isNotEmpty && collections.isEmpty) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return CatalogSummary(
      categories: List.unmodifiable(categories),
      collections: List.unmodifiable(collections),
    );
  }

  @override
  Future<ProductPage> fetchProductPage(ProductListQuery query,
      {CancelToken? cancelToken}) async {
    final json = await _apiClient.getJson(ApiEndpoints.products,
        queryParameters: query.toQueryParameters(), cancelToken: cancelToken);
    return ProductPage.fromJson(json, query, _resolveImageUrl);
  }

  @override
  Future<List<ProductSummary>> fetchCartProducts({
    CancelToken? cancelToken,
  }) async {
    final json = await _apiClient.getJson(
      ApiEndpoints.cartProducts,
      cancelToken: cancelToken,
    );
    final raw = json['products'];
    if (raw is! List) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }

    final products = <ProductSummary>[];
    for (final item in raw) {
      final parsed = ProductSummary.tryParse(item, _resolveImageUrl);
      if (parsed != null) products.add(parsed);
    }
    if (raw.isNotEmpty && products.isEmpty) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return List.unmodifiable(products);
  }

  @override
  Future<ProductDetail> fetchProductDetail(String id,
      {CancelToken? cancelToken}) async {
    final json = await _apiClient.getJson(ApiEndpoints.product(id),
        cancelToken: cancelToken);
    final product = ProductDetail.fromJson(json['product'], _resolveImageUrl);
    if (product == null)
      throw const ApiException(ApiFailureKind.invalidResponse);
    return product;
  }

  String? _resolveImageUrl(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    final parsed = Uri.tryParse(value.trim());
    if (parsed == null) return null;
    final resolved = _apiOrigin.resolveUri(parsed);
    if (resolved.scheme != 'https' ||
        resolved.host.isEmpty ||
        resolved.userInfo.isNotEmpty) return null;
    return resolved.toString();
  }
}
