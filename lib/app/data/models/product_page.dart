import '../../core/network/api_exception.dart';
import 'product_summary.dart';

/// Query for the public, server-filtered product list. Prices remain cents here.
class ProductListQuery {
  const ProductListQuery({
    this.page = 1,
    this.pageSize = 24,
    this.categoryId,
    this.collectionId,
    this.mode,
    this.minPriceMinor,
    this.maxPriceMinor,
    this.sort = 'featured',
    this.search,
  });

  final int page;
  final int pageSize;
  final String? categoryId;
  final String? collectionId;
  final ProductMode? mode;
  final int? minPriceMinor;
  final int? maxPriceMinor;
  final String sort;
  final String? search;

  Map<String, dynamic> toQueryParameters() => {
        'page': page,
        'pageSize': pageSize,
        if (categoryId != null) 'category': categoryId,
        if (collectionId != null) 'collection': collectionId,
        if (mode != null)
          'type': switch (mode!) {
            ProductMode.readyToBuy => 'ready_to_buy',
            ProductMode.easyCustomize => 'easy_customize',
            ProductMode.fullCustom => 'full_custom',
            ProductMode.standard => 'standard',
            ProductMode.catalog => 'catalog',
          },
        if (minPriceMinor != null) 'min': _dollars(minPriceMinor!),
        if (maxPriceMinor != null) 'max': _dollars(maxPriceMinor!),
        'sort': sort,
        if (search?.trim().isNotEmpty == true) 'q': search!.trim(),
      };

  static String _dollars(int cents) =>
      '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
}

class ProductPage {
  const ProductPage({
    required this.products,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.totalPages,
    required this.hasMore,
  });

  final List<ProductSummary> products;
  final int page;
  final int pageSize;
  final int total;
  final int totalPages;
  final bool hasMore;

  factory ProductPage.fromJson(Map<String, dynamic> json,
      ProductListQuery query, String? Function(Object?) resolveImage) {
    const invalid = ApiException(ApiFailureKind.invalidResponse);
    final page = json['page'], pageSize = json['pageSize'];
    final total = json['total'], totalPages = json['totalPages'];
    final hasMore = json['hasMore'], raw = json['products'];
    if (page is! int ||
        page != query.page ||
        page < 1 ||
        page > 100000 ||
        pageSize is! int ||
        pageSize != query.pageSize ||
        pageSize < 1 ||
        pageSize > 100 ||
        total is! int ||
        total < 0 ||
        total > maxSafePriceCents ||
        totalPages is! int ||
        totalPages != (total + pageSize - 1) ~/ pageSize ||
        hasMore is! bool ||
        hasMore != (page < totalPages) ||
        raw is! List) {
      throw invalid;
    }
    final remaining = (total - (page - 1) * pageSize).clamp(0, pageSize);
    if (raw.length != remaining) throw invalid;
    final products = <ProductSummary>[];
    final ids = <String>{};
    for (final item in raw) {
      final product = ProductSummary.tryParse(item, resolveImage);
      if (product == null ||
          product.mode == ProductMode.catalog ||
          product.variants.isEmpty ||
          !ids.add(product.id) ||
          item is! Map ||
          item['variants'] is! List ||
          (item['variants'] as List).length != product.variants.length ||
          item['activeVariantCount'] is! int ||
          item['activeVariantCount'] != product.variants.length ||
          item['priceCents'] is! int ||
          item['priceCents'] != product.minimumPriceMinor) {
        throw invalid;
      }
      products.add(product);
    }
    return ProductPage(
        products: List.unmodifiable(products),
        page: page,
        pageSize: pageSize,
        total: total,
        totalPages: totalPages,
        hasMore: hasMore);
  }
}
