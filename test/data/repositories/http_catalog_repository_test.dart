import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/config/app_config.dart';
import 'package:printine/app/core/network/api_client.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/data/models/product_page.dart';
import 'package:printine/app/data/models/product_summary.dart';
import 'package:printine/app/data/repositories/http_catalog_repository.dart';

Map<String, dynamic> productJson() => {
      'id': 'p1',
      'slug': 'one',
      'title': 'One',
      'imageUrl': '/cover.webp',
      'customizationMode': 'full_custom',
      'priceCents': 2499,
      'activeVariantCount': 1,
      'variants': [
        {'id': 'v1', 'title': 'One', 'priceCents': 2499}
      ],
    };
Map<String, dynamic> responseJson() => {
      'products': [productJson()],
      'page': 1,
      'pageSize': 24,
      'total': 1,
      'totalPages': 1,
      'hasMore': false
    };

class _Adapter implements HttpClientAdapter {
  _Adapter(this.body);
  final Map<String, dynamic> body;
  RequestOptions? request;
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream,
      Future<void>? cancel) async {
    request = options;
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType]
    });
  }

  @override
  void close({bool force = false}) {}
}

HttpCatalogRepository repository(_Adapter adapter) => HttpCatalogRepository(
    apiClient: ApiClient(
        config: AppConfig(apiOrigin: Uri.parse('https://test.printine.dev')),
        dio: Dio()..httpClientAdapter = adapter),
    apiOrigin: Uri.parse('https://test.printine.dev'));

void main() {
  test('GET uses the paginated route and serializes filters and exact cents',
      () async {
    final adapter = _Adapter(responseJson());
    final result = await repository(adapter).fetchProductPage(
        const ProductListQuery(
            categoryId: 'cat_bags',
            collectionId: 'gifts',
            mode: ProductMode.fullCustom,
            minPriceMinor: 1001,
            maxPriceMinor: 2499,
            sort: 'price-asc',
            search: 'Canvas'));
    expect(adapter.request!.path, '/api/store/products');
    expect(adapter.request!.queryParameters, {
      'page': 1,
      'pageSize': 24,
      'category': 'cat_bags',
      'collection': 'gifts',
      'type': 'full_custom',
      'min': '10.01',
      'max': '24.99',
      'sort': 'price-asc',
      'q': 'Canvas'
    });
    expect(result.products.single.imageUrl,
        'https://test.printine.dev/cover.webp');
    expect(result.total, 1);
    expect(result.hasMore, isFalse);
  });

  for (final entry in <String, dynamic>{
    'page': 2,
    'pageSize': 12,
    'totalPages': 2,
    'hasMore': true,
    'total': -1,
    'products': []
  }.entries) {
    test('rejects inconsistent pagination metadata: ${entry.key}', () async {
      final json = responseJson()..[entry.key] = entry.value;
      expect(
          repository(_Adapter(json)).fetchProductPage(const ProductListQuery()),
          throwsA(isA<ApiException>()
              .having((e) => e.kind, 'kind', ApiFailureKind.invalidResponse)));
    });
  }
  test('rejects a malformed product instead of silently shortening a page',
      () async {
    final json = responseJson();
    (json['products'] as List).single['variants'][0]['priceCents'] = -1;
    expect(
        repository(_Adapter(json)).fetchProductPage(const ProductListQuery()),
        throwsA(isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiFailureKind.invalidResponse)));
  });
  test('last-page empty response remains valid past the end of a list',
      () async {
    final json = {
      'products': [],
      'page': 3,
      'pageSize': 24,
      'total': 17,
      'totalPages': 1,
      'hasMore': false
    };
    final result = await repository(_Adapter(json))
        .fetchProductPage(const ProductListQuery(page: 3));
    expect(result.products, isEmpty);
    expect(result.hasMore, isFalse);
  });
}
