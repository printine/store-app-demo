class CategorySummary {
  const CategorySummary({
    required this.id,
    required this.name,
    required this.slug,
    required this.parentId,
    required this.productCount,
    required this.imageUrl,
    this.productIds = const [],
  });

  final String id;
  final String name;
  final String slug;
  final String? parentId;
  final int productCount;
  final String? imageUrl;
  final List<String> productIds;

  bool get isTopLevel => parentId == null || parentId!.isEmpty;

  static CategorySummary? tryParse(
    Object? value, {
    String? Function(Object?)? resolveImage,
  }) {
    if (value is! Map) return null;
    final id = value['id'];
    final name = value['name'];
    final slug = value['slug'];
    if (id is! String || name is! String || slug is! String) return null;
    if (id.isEmpty || name.isEmpty || slug.isEmpty) return null;
    final parent = value['parentId'];
    final count = value['productCount'];
    return CategorySummary(
      id: id,
      name: name,
      slug: slug,
      parentId: parent is String && parent.isNotEmpty ? parent : null,
      productCount: count is num ? count.toInt() : 0,
      imageUrl: resolveImage?.call(value['imageUrl']),
      productIds: List.unmodifiable(
        value['productIds'] is List
            ? (value['productIds'] as List).whereType<String>()
            : const <String>[],
      ),
    );
  }
}
