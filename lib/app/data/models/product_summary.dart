enum ProductMode {
  readyToBuy('product.mode.ready'),
  easyCustomize('product.mode.easy'),
  fullCustom('product.mode.full'),
  standard('product.mode.standard'),
  catalog('product.mode.catalog');

  const ProductMode(this.labelKey);

  final String labelKey;

  static ProductMode fromApi(String? value) {
    switch (value) {
      case 'ready_to_buy':
        return ProductMode.readyToBuy;
      case 'easy_customize':
        return ProductMode.easyCustomize;
      case 'full_custom':
        return ProductMode.fullCustom;
      case 'standard':
        return ProductMode.standard;
      default:
        return ProductMode.catalog;
    }
  }
}

/// Largest integer that can be represented exactly by a JSON/JavaScript
/// consumer. Prices above this cannot be trusted as cents, even though Dart
/// itself can hold wider integers.
const int maxSafePriceCents = 9007199254740991;

class ProductVariantSummary {
  const ProductVariantSummary({
    required this.id,
    required this.title,
    required this.priceCents,
    this.optionValues = const {},
    this.compareAtCents,
  });

  final String id;
  final String title;
  final int priceCents;
  final Map<String, String> optionValues;
  final int? compareAtCents;

  /// The backend contract is non-negative integer cents. Doubles (including
  /// 12.0, NaN and Infinity), negative values and values beyond the safe
  /// integer bound are rejected rather than truncated or clamped.
  static ProductVariantSummary? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final price = value['priceCents'];
    if (id is! String || id.isEmpty) return null;
    if (price is! int || price < 0 || price > maxSafePriceCents) return null;
    final title = value['title'];
    final options = value['optionValues'];
    final compare = value['compareAtCents'];
    return ProductVariantSummary(
      id: id,
      title: title is String ? title : '',
      priceCents: price,
      optionValues: options is Map ? Map.unmodifiable({
        for (final entry in options.entries)
          if (entry.key is String && entry.value is String)
            entry.key as String: entry.value as String,
      }) : const {},
      compareAtCents: compare is int && compare >= 0 && compare <= maxSafePriceCents ? compare : null,
    );
  }
}

/// A card summary from the public product list or legacy cart-product lookup.
///
/// This endpoint does not provide gallery, description, stock, or availability
/// fields, so none are represented here.
class ProductSummary {
  const ProductSummary({
    required this.id,
    required this.slug,
    required this.title,
    required this.imageUrl,
    required this.mode,
    required this.variants,
  });

  final String id;
  final String slug;
  final String title;
  final String? imageUrl;
  final ProductMode mode;
  final List<ProductVariantSummary> variants;

  int? get minimumPriceMinor {
    if (variants.isEmpty) return null;
    return variants
        .map((variant) => variant.priceCents)
        .reduce((a, b) => a < b ? a : b);
  }

  bool get hasVaryingPrices {
    if (variants.length < 2) return false;
    final first = variants.first.priceCents;
    return variants.any((variant) => variant.priceCents != first);
  }

  static ProductSummary? tryParse(
      Object? value, String? Function(Object?) resolveImage) {
    if (value is! Map) return null;
    final id = value['id'];
    final title = value['title'];
    if (id is! String || id.isEmpty || title is! String || title.isEmpty) {
      return null;
    }
    final slug = value['slug'];
    final mode = value['customizationMode'];
    final variants = value['variants'];
    final parsedVariants = <ProductVariantSummary>[];
    if (variants is List) {
      for (final variant in variants) {
        final parsed = ProductVariantSummary.tryParse(variant);
        if (parsed != null) parsedVariants.add(parsed);
      }
    }
    return ProductSummary(
      id: id,
      slug: slug is String ? slug : '',
      title: title,
      imageUrl: resolveImage(value['imageUrl']),
      mode: ProductMode.fromApi(mode is String ? mode : null),
      variants: List.unmodifiable(parsedVariants),
    );
  }
}
