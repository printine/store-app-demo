import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../core/models/load_phase.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/category_summary.dart';
import '../../data/models/product_page.dart';
import '../../data/models/product_summary.dart';
import '../../data/repositories/catalog_repository.dart';

class HomeController extends GetxController {
  HomeController(this._repository);
  final CatalogRepository _repository;
  final categoryPhase = LoadPhase.loading.obs;
  final productPhase = LoadPhase.loading.obs;
  final RxList<CategorySummary> categories = <CategorySummary>[].obs;
  final RxList<ProductSummary> products = <ProductSummary>[].obs;
  final Rxn<ApiException> categoryError = Rxn<ApiException>();
  final Rxn<ApiException> productError = Rxn<ApiException>();
  int _categorySerial = 0, _productSerial = 0;
  bool _hasCategories = false, _hasProducts = false;
  CancelToken? _categoryToken, _productToken;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  @override
  void onClose() {
    ++_categorySerial;
    ++_productSerial;
    _categoryToken?.cancel();
    _productToken?.cancel();
    super.onClose();
  }

  Future<bool> refresh() => load(preserve: true);

  Future<bool> load({bool preserve = false}) async {
    final results = await Future.wait<bool>([
      loadCategories(preserve: preserve),
      loadProducts(preserve: preserve),
    ]);
    return results.every((success) => success);
  }

  Future<bool> loadCategories({bool preserve = true}) async {
    final serial = ++_categorySerial;
    _categoryToken?.cancel();
    final token = _categoryToken = CancelToken();
    if (!preserve || !_hasCategories) categoryPhase.value = LoadPhase.loading;
    categoryError.value = null;
    try {
      final result = await _repository.fetchCategories(cancelToken: token);
      if (isClosed || serial != _categorySerial) return false;
      categories.assignAll(result.where((category) => category.isTopLevel));
      _hasCategories = true;
      categoryPhase.value =
          categories.isEmpty ? LoadPhase.empty : LoadPhase.ready;
      return true;
    } on ApiException catch (failure) {
      if (isClosed || serial != _categorySerial) return false;
      categoryError.value = failure;
    } catch (_) {
      if (isClosed || serial != _categorySerial) return false;
      categoryError.value = const ApiException(ApiFailureKind.unknown);
    }
    if (!_hasCategories) categoryPhase.value = LoadPhase.error;
    return false;
  }

  Future<bool> loadProducts({bool preserve = true}) async {
    final serial = ++_productSerial;
    _productToken?.cancel();
    final token = _productToken = CancelToken();
    if (!preserve || !_hasProducts) productPhase.value = LoadPhase.loading;
    productError.value = null;
    try {
      final result = await _repository.fetchProductPage(
          const ProductListQuery(pageSize: 2),
          cancelToken: token);
      if (isClosed || serial != _productSerial) return false;
      products.assignAll(result.products);
      _hasProducts = true;
      productPhase.value = products.isEmpty ? LoadPhase.empty : LoadPhase.ready;
      return true;
    } on ApiException catch (failure) {
      if (isClosed || serial != _productSerial) return false;
      productError.value = failure;
    } catch (_) {
      if (isClosed || serial != _productSerial) return false;
      productError.value = const ApiException(ApiFailureKind.unknown);
    }
    if (!_hasProducts) productPhase.value = LoadPhase.error;
    return false;
  }
}
