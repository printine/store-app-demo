import '../../data/models/product_summary.dart';
import '../../data/models/product_page.dart';

enum ShopSort {
  featured('shop.sortFeatured', 'featured'),
  priceAscending('shop.sortPriceAscending', 'price-asc'),
  priceDescending('shop.sortPriceDescending', 'price-desc'),
  newest('shop.sortNewest', 'newest');

  const ShopSort(this.labelKey, this.apiValue);
  final String labelKey;
  final String apiValue;
}

enum ShopPriceRange {
  any('shop.anyPrice', null, null),
  under25('shop.under25', null, 2499),
  from25to50('shop.from25to50', 2500, 5000),
  from50to100('shop.from50to100', 5000, 10000),
  over100('shop.over100', 10001, null);

  const ShopPriceRange(this.labelKey, this.min, this.max);
  final String labelKey;
  final int? min;
  final int? max;
}

class ShopFilters {
  const ShopFilters({
    this.categoryId,
    this.collectionId,
    this.mode,
    this.minPriceMinor,
    this.maxPriceMinor,
    this.sort = ShopSort.featured,
  });

  final String? categoryId;
  final String? collectionId;
  final ProductMode? mode;
  final int? minPriceMinor;
  final int? maxPriceMinor;
  final ShopSort sort;

  ProductListQuery query({int page = 1, int pageSize = 24}) => ProductListQuery(
      page: page,
      pageSize: pageSize,
      categoryId: categoryId,
      collectionId: collectionId,
      mode: mode,
      minPriceMinor: minPriceMinor,
      maxPriceMinor: maxPriceMinor,
      sort: sort.apiValue);

  @override
  bool operator ==(Object other) =>
      other is ShopFilters &&
      categoryId == other.categoryId &&
      collectionId == other.collectionId &&
      mode == other.mode &&
      minPriceMinor == other.minPriceMinor &&
      maxPriceMinor == other.maxPriceMinor &&
      sort == other.sort;

  @override
  int get hashCode => Object.hash(
      categoryId, collectionId, mode, minPriceMinor, maxPriceMinor, sort);

  int get activeCount =>
      (categoryId == null ? 0 : 1) +
      (collectionId == null ? 0 : 1) +
      (mode == null ? 0 : 1) +
      (minPriceMinor == null && maxPriceMinor == null ? 0 : 1) +
      (sort == ShopSort.featured ? 0 : 1);

  ShopFilters withCategory(String? id) => ShopFilters(
        categoryId: id,
        collectionId: collectionId,
        mode: mode,
        minPriceMinor: minPriceMinor,
        maxPriceMinor: maxPriceMinor,
        sort: sort,
      );

  /// Parse dollars as integer cents without floating-point rounding.
  static int? parsePrice(String value) {
    final input = value.trim();
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(input)) return null;
    final parts = input.split('.');
    final dollars = int.tryParse(parts.first);
    if (dollars == null || dollars > maxSafePriceCents ~/ 100) return null;
    final cents = parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0'));
    final total = dollars * 100 + cents;
    return total <= maxSafePriceCents ? total : null;
  }

  static String formatPrice(int? cents) => cents == null
      ? ''
      : '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';
}
