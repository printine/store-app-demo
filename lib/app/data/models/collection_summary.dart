class CollectionSummary {
  const CollectionSummary({
    required this.id,
    required this.name,
    required this.slug,
    this.productIds = const [],
  });

  final String id;
  final String name;
  final String slug;
  final List<String> productIds;

  static CollectionSummary? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final name = value['name'];
    final slug = value['slug'];
    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        name.isEmpty ||
        slug is! String ||
        slug.isEmpty) return null;
    return CollectionSummary(
      id: id,
      name: name,
      slug: slug,
      productIds: List.unmodifiable(
        value['productIds'] is List
            ? (value['productIds'] as List).whereType<String>()
            : const <String>[],
      ),
    );
  }
}
