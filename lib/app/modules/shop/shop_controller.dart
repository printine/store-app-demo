import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../data/models/catalog_summary.dart';
import '../../data/models/product_page.dart';
import '../../data/models/product_summary.dart';
import '../../data/repositories/catalog_repository.dart';
import 'shop_filters.dart';

class ShopController extends GetxController {
  ShopController(this._repository, {this.pageSize = 24});

  final CatalogRepository _repository;
  final int pageSize;
  final RxList<ProductSummary> products = <ProductSummary>[].obs;
  final catalog = const CatalogSummary().obs;
  final filters = const ShopFilters().obs;
  final Rxn<ApiException> catalogError = Rxn<ApiException>();
  final RxBool hasLoaded = false.obs;
  final RxBool isInitialLoading = true.obs;
  final RxBool isRefreshing = false.obs;
  final RxBool isLoadingMore = false.obs;
  final RxBool hasMore = false.obs;
  final RxInt queryRevision = 0.obs;
  final Rxn<ApiException> initialError = Rxn<ApiException>();
  final Rxn<ApiException> refreshError = Rxn<ApiException>();
  final Rxn<ApiException> loadMoreError = Rxn<ApiException>();

  int _requestSerial = 0;
  int _page = 0;
  int get currentPage => _page;
  CancelToken? _cancelToken;

  Future<bool> selectCategory(String? id) =>
      applyFilters(filters.value.withCategory(id));

  Future<bool> applyFilters(ShopFilters value) {
    if (value == filters.value && hasLoaded.value) return Future.value(true);
    filters.value = value;
    queryRevision.value++;
    return _loadFirstPage(preserve: false);
  }

  Future<bool> clearFilters() => applyFilters(const ShopFilters());

  @override
  void onInit() {
    super.onInit();
    loadInitial();
  }

  @override
  void onClose() {
    ++_requestSerial;
    _cancelToken?.cancel();
    super.onClose();
  }

  Future<bool> loadInitial() => _loadFirstPage(preserve: false);
  Future<bool> refresh() => _loadFirstPage(preserve: true);

  Future<bool> _loadFirstPage({required bool preserve}) async {
    final serial = ++_requestSerial;
    _cancelToken?.cancel();
    final token = _cancelToken = CancelToken();
    final selection = filters.value;
    final keepContent = preserve && hasLoaded.value;
    isLoadingMore.value = false;
    loadMoreError.value = null;
    refreshError.value = null;
    initialError.value = null;
    if (keepContent) {
      isRefreshing.value = true;
    } else {
      hasLoaded.value = false;
      isInitialLoading.value = true;
      isRefreshing.value = false;
      _page = 0;
      hasMore.value = false;
      products.clear();
    }
    try {
      final result = await Future.wait<Object>([
        _repository.fetchProductPage(selection.query(pageSize: pageSize),
            cancelToken: token),
        _fetchCatalog(token),
      ]);
      if (isClosed || serial != _requestSerial) return false;
      final page = result[0] as ProductPage;
      products.assignAll(page.products);
      _page = page.page;
      hasMore.value = page.hasMore;
      final directory =
          result[1] as ({CatalogSummary? data, ApiException? error});
      if (directory.data != null) catalog.value = directory.data!;
      catalogError.value = directory.error;
      hasLoaded.value = true;
      isInitialLoading.value = false;
      isRefreshing.value = false;
      return true;
    } on ApiException catch (failure) {
      if (isClosed || serial != _requestSerial) return false;
      _applyFailure(failure);
      return false;
    } catch (_) {
      if (isClosed || serial != _requestSerial) return false;
      _applyFailure(const ApiException(ApiFailureKind.unknown));
      return false;
    }
  }

  Future<bool> loadMore() async {
    if (isClosed ||
        !hasLoaded.value ||
        isInitialLoading.value ||
        isRefreshing.value ||
        isLoadingMore.value) return false;
    if (!hasMore.value) return true;
    final serial = _requestSerial;
    final selection = filters.value;
    final nextPage = _page + 1;
    isLoadingMore.value = true;
    loadMoreError.value = null;
    try {
      final result = await _repository.fetchProductPage(
          selection.query(page: nextPage, pageSize: pageSize),
          cancelToken: _cancelToken);
      if (isClosed || serial != _requestSerial) return false;
      // OFFSET boundaries can shift when products are edited between requests.
      final ids = products.map((product) => product.id).toSet();
      products.addAll(result.products.where((product) => ids.add(product.id)));
      _page = result.page;
      hasMore.value = result.hasMore;
      isLoadingMore.value = false;
      return true;
    } on ApiException catch (failure) {
      if (isClosed || serial != _requestSerial) return false;
      loadMoreError.value = failure;
    } catch (_) {
      if (isClosed || serial != _requestSerial) return false;
      loadMoreError.value = const ApiException(ApiFailureKind.unknown);
    }
    isLoadingMore.value = false;
    return false;
  }

  Future<({CatalogSummary? data, ApiException? error})> _fetchCatalog(
      CancelToken token) async {
    try {
      return (
        data: await _repository.fetchCatalog(cancelToken: token),
        error: null
      );
    } on ApiException catch (failure) {
      return (data: null, error: failure);
    } catch (_) {
      return (data: null, error: const ApiException(ApiFailureKind.unknown));
    }
  }

  void _applyFailure(ApiException failure) {
    isInitialLoading.value = false;
    isRefreshing.value = false;
    if (hasLoaded.value) {
      refreshError.value = failure;
    } else {
      initialError.value = failure;
    }
  }
}
