import 'package:dio/dio.dart';

import '../models/category_summary.dart';
import '../models/catalog_summary.dart';
import '../models/product_summary.dart';
import '../models/product_detail.dart';
import '../models/product_page.dart';

abstract interface class CatalogRepository {
  Future<CatalogSummary> fetchCatalog({CancelToken? cancelToken});

  Future<List<CategorySummary>> fetchCategories({CancelToken? cancelToken});

  Future<ProductPage> fetchProductPage(ProductListQuery query,
      {CancelToken? cancelToken});

  /// Legacy complete summaries for validating every line in the shopping bag.
  Future<List<ProductSummary>> fetchCartProducts({CancelToken? cancelToken});
  Future<ProductDetail> fetchProductDetail(String id,
      {CancelToken? cancelToken});
}
