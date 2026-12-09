import 'product_summary.dart';

class ProductMedia {
  const ProductMedia({required this.id, required this.url, required this.type,
    required this.name});
  final String id, url, type, name;
  bool get isVideo => type == 'video';
}

class ProductOptionValue {
  const ProductOptionValue(this.value, {this.colorHex});
  final String value;
  final String? colorHex;
}

class ProductOption {
  const ProductOption(this.name, this.values);
  final String name;
  final List<ProductOptionValue> values;
}

class ProductFact {
  const ProductFact(this.label, this.value);
  final String label, value;
}

class ProductLabel {
  const ProductLabel({required this.name, this.id});
  final String name;
  final String? id;
}

class ProductPackageRow {
  const ProductPackageRow({required this.id, required this.title, required this.size});
  final String id, title;
  final Map<String, num> size;

  static ProductPackageRow? parse(Object? raw) {
    if (raw is! Map || raw['id'] is! String || raw['title'] is! String) return null;
    final values = <String, num>{};
    final size = raw['size'];
    if (size is Map) {
      for (final key in ['lengthCm', 'widthCm', 'heightCm', 'weightGrams', 'volumeCm3']) {
        final value = size[key];
        if (value is num && value.isFinite && value >= 0) values[key] = value;
      }
    }
    return ProductPackageRow(id: raw['id'], title: raw['title'], size: Map.unmodifiable(values));
  }
}

/// The public aggregate DTO. It stays compatible with existing cart/design
/// callers while keeping detailed media and reference specifications separate.
class ProductDetail extends ProductSummary {
  const ProductDetail({required super.id, required super.slug, required super.title,
    required super.imageUrl, required super.mode, required super.variants,
    this.sourceKind = '', this.description = '', this.descriptionHtml,
    this.media = const [], this.options = const [], this.attributes = const [],
    this.productionTime, this.material, this.productionProcess, this.designerName,
    this.tags = const [], this.categories = const [], this.collections = const [],
    this.sizeRows = const [], this.modelPackageRows = const [],
    this.specifications = const []});

  final String sourceKind, description;
  final String? descriptionHtml, productionTime, material, productionProcess, designerName;
  final List<ProductMedia> media;
  final List<ProductOption> options;
  final List<ProductFact> attributes;
  final List<String> tags;
  final List<ProductLabel> categories, collections;
  final List<ProductPackageRow> sizeRows, modelPackageRows;
  // Reference Model choices are not priced store SKU identities.
  final List<ProductOption> specifications;

  bool get hasDescription => description.isNotEmpty || (descriptionHtml?.isNotEmpty ?? false);

  /// Variant package rows when any cell has a measurement; otherwise the
  /// frozen model's package rows. Matches the web detail table choice.
  List<ProductPackageRow> get measuredPackageRows {
    bool measured(List<ProductPackageRow> rows) => rows.any((row) => row.size.isNotEmpty);
    if (measured(sizeRows)) return sizeRows;
    if (measured(modelPackageRows)) return modelPackageRows;
    return const [];
  }

  bool get packageRowsAreModelReference =>
      !sizeRows.any((row) => row.size.isNotEmpty) && measuredPackageRows.isNotEmpty;
  bool get hasInformation => hasDescription || attributes.isNotEmpty || productionTime != null ||
      material != null || productionProcess != null || designerName != null ||
      tags.isNotEmpty || categories.isNotEmpty || collections.isNotEmpty;

  factory ProductDetail.fromSummary(ProductSummary product) => ProductDetail(
    id: product.id, slug: product.slug, title: product.title, imageUrl: product.imageUrl,
    mode: product.mode, variants: product.variants,
    media: product.imageUrl == null ? const [] : [ProductMedia(
      id: 'cover', url: product.imageUrl!, type: 'image', name: product.title)],
  );

  static ProductDetail? fromJson(Object? raw, String? Function(Object?) resolveUrl) {
    if (raw is! Map || raw['currency'] != 'USD' || raw['media'] is! List || raw['variants'] is! List) return null;
    final summary = ProductSummary.tryParse(raw, resolveUrl);
    if (summary == null || summary.mode == ProductMode.catalog || summary.variants.isEmpty) return null;
    final media = <ProductMedia>[];
    final seen = <String>{};
    for (final item in raw['media'] as List) {
      if (item is! Map) continue;
      final id = text(item['id']), type = text(item['type']);
      final url = resolveUrl(item['url']);
      if (id == null || !seen.add(id) || url == null || !['image', 'video'].contains(type)) continue;
      media.add(ProductMedia(id: id, url: url, type: type!, name: text(item['name']) ?? summary.title));
    }
    final options = <ProductOption>[];
    final rawOptions = raw['options'];
    if (rawOptions is List) {
      for (final option in rawOptions) {
        if (option is! Map || text(option['name']) == null || option['values'] is! List) continue;
        final values = <ProductOptionValue>[];
        for (final value in option['values'] as List) {
          if (value is! Map || text(value['value']) == null) continue;
          final hex = text(value['colorHex']);
          values.add(ProductOptionValue(text(value['value'])!,
            colorHex: hex != null && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex) ? hex : null));
        }
        if (values.isNotEmpty) options.add(ProductOption(option['name'], List.unmodifiable(values)));
      }
    }
    final facts = <ProductFact>[];
    final rawFacts = raw['attributes'];
    if (rawFacts is List) {
      for (final item in rawFacts) {
        if (item is Map && text(item['label']) != null && text(item['value']) != null) {
          facts.add(ProductFact(text(item['label'])!, text(item['value'])!));
        }
      }
    }
    List<ProductPackageRow> packages(String key) => raw[key] is List
      ? List.unmodifiable((raw[key] as List).map(ProductPackageRow.parse).whereType<ProductPackageRow>()) : const [];
    List<ProductLabel> labels(String key) {
      final value = raw[key];
      if (value is! List) return const [];
      final parsed = <ProductLabel>[];
      for (final item in value) {
        if (item is! Map) continue;
        final name = text(item['name']);
        if (name == null) continue;
        parsed.add(ProductLabel(name: name, id: text(item['id'])));
      }
      return List.unmodifiable(parsed);
    }
    final specifications = <ProductOption>[];
    if (raw['specifications'] is List) {
      for (final item in raw['specifications'] as List) {
        if (item is! Map || text(item['name']) == null || item['values'] is! List) continue;
        final values = (item['values'] as List).map(text).whereType<String>()
          .map((value) => ProductOptionValue(value)).toList();
        if (values.isNotEmpty) specifications.add(ProductOption(item['name'], List.unmodifiable(values)));
      }
    }
    final images = media.where((item) => !item.isVideo);
    return ProductDetail(id: summary.id, slug: summary.slug, title: summary.title,
      // media applies the merchant's cover/visibility rules. A raw imageUrl
      // may reference a hidden upload and must not override that ordering.
      imageUrl: images.isEmpty ? null : images.first.url,
      mode: summary.mode, variants: summary.variants,
      sourceKind: text(raw['sourceKind']) ?? '', description: text(raw['description']) ?? '',
      descriptionHtml: text(raw['descriptionHtml']),
      media: List.unmodifiable(media), options: List.unmodifiable(options), attributes: List.unmodifiable(facts),
      productionTime: text(raw['productionTime']), material: text(raw['material']),
      productionProcess: text(raw['productionProcess']), designerName: text(raw['designerName']),
      tags: raw['tags'] is List ? List.unmodifiable((raw['tags'] as List).map(text).whereType<String>()) : const [],
      categories: labels('categories'), collections: labels('collections'),
      sizeRows: packages('sizeRows'), modelPackageRows: packages('modelPackageRows'),
      specifications: List.unmodifiable(specifications),
    );
  }

  static String? text(Object? value) => value is String && value.trim().isNotEmpty ? value.trim() : null;
}
