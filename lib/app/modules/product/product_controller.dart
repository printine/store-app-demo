import 'package:get/get.dart';
import 'package:dio/dio.dart';

import '../../core/models/load_phase.dart';
import '../../core/network/api_exception.dart';
import '../../core/services/cart_service.dart';
import '../../data/models/product_summary.dart';
import '../../data/models/product_detail.dart';
import '../../data/repositories/catalog_repository.dart';

class ProductController extends GetxController {
  ProductController(this._catalogRepository, this._cart);

  final CatalogRepository _catalogRepository;
  final CartService _cart;

  final Rx<LoadPhase> phase = LoadPhase.loading.obs;
  final Rxn<ProductSummary> product = Rxn<ProductSummary>();
  final Rxn<ApiException> error = Rxn<ApiException>();
  final RxInt quantity = 1.obs;
  final RxnString selectedVariantId = RxnString();
  final RxBool isAdding = false.obs;
  final RxBool customizationReady = false.obs;
  Future<bool> Function()? _customAdd;
  CancelToken? _loadCancel;
  int _loadVersion = 0;
  ProductDetail? get details =>
      product.value is ProductDetail ? product.value as ProductDetail : null;

  String get productId => Get.parameters['productId'] ?? '';

  ProductVariantSummary? get selectedVariant {
    final current = product.value;
    final id = selectedVariantId.value;
    if (current == null || id == null) return null;
    for (final variant in current.variants) {
      if (variant.id == id) return variant;
    }
    return null;
  }

  bool get canAdd {
    final mode = product.value?.mode;
    return phase.value == LoadPhase.ready &&
        (mode == ProductMode.standard ||
            mode == ProductMode.readyToBuy ||
            mode == ProductMode.easyCustomize && customizationReady.value) &&
        selectedVariant != null;
  }

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    final version = ++_loadVersion;
    _loadCancel?.cancel();
    final cancel = CancelToken();
    _loadCancel = cancel;
    final previousVariant = selectedVariantId.value;
    phase.value = LoadPhase.loading;
    error.value = null;
    product.value = null;
    try {
      final found = await _catalogRepository.fetchProductDetail(productId,
          cancelToken: cancel);
      if (version != _loadVersion || cancel.isCancelled) return;
      product.value = found;
      selectedVariantId.value =
          found.variants.any((item) => item.id == previousVariant)
              ? previousVariant
              : found.variants.first.id;
      _cart.catalog[found.id] = found;
      phase.value = LoadPhase.ready;
    } on ApiException catch (failure) {
      if (version != _loadVersion || cancel.isCancelled) return;
      error.value = failure;
      phase.value = [ApiFailureKind.notFound, ApiFailureKind.conflict]
              .contains(failure.kind)
          ? LoadPhase.empty
          : LoadPhase.error;
    } catch (_) {
      if (version != _loadVersion || cancel.isCancelled) return;
      error.value = const ApiException(ApiFailureKind.unknown);
      phase.value = LoadPhase.error;
    }
  }

  void selectVariant(String id) {
    if (isAdding.value) return;
    if (product.value?.variants.any((variant) => variant.id == id) ?? false) {
      if (selectedVariantId.value != id) setCustomizationAction(null);
      selectedVariantId.value = id;
    }
  }

  void chooseOption(String name, String value) {
    final candidates = product.value?.variants
            .where((variant) => variant.optionValues[name] == value)
            .toList() ??
        [];
    if (candidates.isEmpty) return;
    final current = selectedVariant?.optionValues ?? const <String, String>{};
    int score(ProductVariantSummary variant) => current.entries
        .where((entry) =>
            entry.key != name && variant.optionValues[entry.key] == entry.value)
        .length;
    var best = candidates.first;
    for (final variant in candidates.skip(1)) {
      if (score(variant) > score(best)) best = variant;
    }
    selectVariant(best.id);
  }

  @override
  void onClose() {
    _loadVersion++;
    _loadCancel?.cancel();
    super.onClose();
  }

  void setQuantity(int value) {
    if (isAdding.value) return;
    quantity.value = value.clamp(1, 99);
  }

  void setCustomizationAction(Future<bool> Function()? action) {
    _customAdd = action;
    customizationReady.value = action != null;
  }

  Future<bool> addToBag() async {
    final current = product.value;
    final variant = selectedVariant;
    if (current == null || variant == null || !canAdd || isAdding.value)
      return false;
    isAdding.value = true;
    try {
      return current.mode == ProductMode.easyCustomize
          ? await (_customAdd?.call() ?? Future.value(false))
          : await _cart.add(current, variant, quantity.value);
    } finally {
      isAdding.value = false;
    }
  }
}
