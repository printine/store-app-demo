import 'category_summary.dart';
import 'collection_summary.dart';

class CatalogSummary {
  const CatalogSummary(
      {this.categories = const [], this.collections = const []});

  final List<CategorySummary> categories;
  final List<CollectionSummary> collections;
}
