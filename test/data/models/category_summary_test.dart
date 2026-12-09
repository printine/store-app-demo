import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/data/models/category_summary.dart';

void main() {
  test('category parses the catalog image URL through the API origin', () {
    final category = CategorySummary.tryParse(
      {
        'id': 'cat_apparel',
        'name': 'Apparel',
        'slug': 'apparel',
        'parentId': null,
        'productCount': 2,
        'productIds': ['prd_tote', null, 42],
        'imageUrl': '/api/store/catalog-images/cat_apparel',
      },
      resolveImage: (value) =>
          value is String ? 'https://demo.printine.dev$value' : null,
    );

    expect(
      category?.imageUrl,
      'https://demo.printine.dev/api/store/catalog-images/cat_apparel',
    );
    expect(category?.productIds, ['prd_tote']);
  });

  test('category without an uploaded image keeps a null fallback', () {
    final category = CategorySummary.tryParse({
      'id': 'cat_mugs',
      'name': 'Mugs',
      'slug': 'mugs',
      'productCount': 1,
    });
    expect(category?.imageUrl, isNull);
  });
}
