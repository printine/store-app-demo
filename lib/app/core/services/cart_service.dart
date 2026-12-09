import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';

import '../../data/models/cart_line.dart';
import '../../data/models/product_summary.dart';
import '../../data/repositories/cart_repository.dart';
import '../../data/repositories/catalog_repository.dart';
import '../network/api_exception.dart';
import '../storage/storage_keys.dart';
import '../storage/storage_service.dart';
import '../utils/ids.dart';
import 'session_service.dart';

/// Owns the guest and account bag.
///
/// Guest lines are non-sensitive product/variant/quantity and design IDs kept in
/// GetStorage. Account lines always come from the server. Account mutations are
/// serialized so a fast quantity tap cannot overtake a previous write.
class CartService extends GetxService {
  CartService({
    required CartRepository cartRepository,
    required CatalogRepository catalogRepository,
    required SessionService session,
    required StorageService storage,
  })  : _cartRepository = cartRepository,
        _catalogRepository = catalogRepository,
        _session = session,
        _storage = storage;

  final CartRepository _cartRepository;
  final CatalogRepository _catalogRepository;
  final SessionService _session;
  final StorageService _storage;

  final RxList<CartLine> guestLines = <CartLine>[].obs;
  final RxList<CartLine> accountLines = <CartLine>[].obs;
  final RxMap<String, ProductSummary> catalog = <String, ProductSummary>{}.obs;
  final RxBool catalogLoaded = false.obs;
  final RxBool isSyncing = false.obs;
  final RxBool isMutating = false.obs;
  final RxBool hasLoadedAccount = false.obs;
  final RxBool persistFailed = false.obs;
  final RxBool guestDesignsUnavailable = false.obs;
  final RxBool checkingGuestDesigns = false.obs;
  final RxInt itemCount = 0.obs;
  final Rxn<ApiException> error = Rxn<ApiException>();
  final Rxn<ApiException> catalogError = Rxn<ApiException>();

  Worker? _sessionWorker;
  Future<void> _tail = Future<void>.value();
  String? _pendingMergeId;
  List<CartLine>? _pendingMergeLines;
  Future<bool>? _mergeInFlight;
  String? _paidGuestPayment;
  bool _paidGuestPaymentPersisted = false;

  bool get isAuthenticated => _session.isAuthenticated;
  bool get hasPendingMerge => isAuthenticated && guestLines.isNotEmpty;
  List<CartLine> get lines => (!isAuthenticated || guestLines.isNotEmpty)
      ? guestLines.toList(growable: false)
      : accountLines.toList(growable: false);
  bool get isEmpty => lines.isEmpty;

  void _recount() {
    itemCount.value = lines.fold(0, (total, line) => total + line.quantity);
  }

  @override
  void onInit() {
    super.onInit();
    _loadGuestLines();
    _sessionWorker = ever(_session.customer, (_) {
      unawaited(_syncSession());
    });
    if (_session.isAuthenticated) unawaited(_syncSession());
  }

  @override
  void onClose() {
    _sessionWorker?.dispose();
    super.onClose();
  }

  ProductSummary? productFor(CartLine line) => catalog[line.productId];

  ProductVariantSummary? variantFor(CartLine line) {
    final product = productFor(line);
    if (product == null) return null;
    for (final variant in product.variants) {
      if (variant.id == line.variantId) return variant;
    }
    return null;
  }

  int? get subtotalMinor {
    var total = 0;
    for (final line in lines) {
      final variant = variantFor(line);
      if (variant == null) return null;
      total += variant.priceCents * line.quantity;
    }
    return total;
  }

  Future<void> ensureCatalog({bool force = false}) async {
    if (catalogLoaded.value && !force) return;
    catalogError.value = null;
    try {
      final products = await _catalogRepository.fetchCartProducts();
      catalog
        ..clear()
        ..addEntries(products.map((product) => MapEntry(product.id, product)));
      catalogLoaded.value = true;
    } on ApiException catch (failure) {
      catalogError.value = failure;
    } catch (_) {
      catalogError.value = const ApiException(ApiFailureKind.unknown);
    }
  }

  Future<void> loadForBag() async {
    if (isAuthenticated) {
      if (guestLines.isNotEmpty) await mergeGuestLines();
      await refreshAccount();
    }
    await ensureCatalog();
    await _checkGuestDesigns();
  }

  Future<void> _checkGuestDesigns() async {
    guestDesignsUnavailable.value = false;
    if (isAuthenticated ||
        !_session.persistsGuestIdentity ||
        !guestLines.any((line) => line.hasDesign)) return;
    checkingGuestDesigns.value = true;
    try {
      final identity = await _session.guestDesignIdentity();
      guestDesignsUnavailable.value = identity == null ||
          guestLines.any(
              (line) => line.hasDesign && line.guestIdentityId != identity);
    } catch (_) {
      guestDesignsUnavailable.value = true;
    } finally {
      checkingGuestDesigns.value = false;
    }
  }

  Future<void> refreshAccount() async {
    if (!isAuthenticated) return;
    final owner = _session.customer.value!.id;
    isSyncing.value = true;
    error.value = null;
    try {
      final result = await _cartRepository.fetch();
      if (_session.customer.value?.id != owner) return;
      accountLines.assignAll(result);
      hasLoadedAccount.value = true;
      _recount();
    } on ApiException catch (failure) {
      if (_session.customer.value?.id != owner) return;
      _applyError(failure);
    } catch (_) {
      if (_session.customer.value?.id != owner) return;
      _applyError(const ApiException(ApiFailureKind.unknown));
    } finally {
      isSyncing.value = false;
    }
  }

  Future<bool> add(
    ProductSummary product,
    ProductVariantSummary variant,
    int quantity,
  ) async {
    if (quantity < 1 || quantity > 99) return false;
    catalog[product.id] = product;
    if (!isAuthenticated || guestLines.isNotEmpty) {
      final line = CartLine(
        id: 'guest_${product.id}_${variant.id}',
        productId: product.id,
        variantId: variant.id,
        quantity: quantity,
      );
      final existing =
          guestLines.indexWhere((item) => item.lineKey == line.lineKey);
      if (existing >= 0) {
        guestLines[existing] = guestLines[existing].copyWith(
          quantity:
              (guestLines[existing].quantity + quantity).clamp(1, 99).toInt(),
        );
      } else {
        guestLines.add(line);
      }
      guestLines.refresh();
      _recount();
      return _persistGuestLines();
    }
    return _runMutation(
      () => _cartRepository.add(
        CartLine(
          id: '',
          productId: product.id,
          variantId: variant.id,
          quantity: quantity,
        ),
        mutationId: newCartMutationId(),
      ),
    );
  }

  Future<bool> setQuantity(CartLine line, int quantity) async {
    if (quantity < 1 || quantity > 99) return false;
    if (!isAuthenticated || guestLines.isNotEmpty) {
      final index =
          guestLines.indexWhere((item) => item.lineKey == line.lineKey);
      if (index < 0) return false;
      guestLines[index] = guestLines[index].copyWith(quantity: quantity);
      guestLines.refresh();
      _recount();
      return _persistGuestLines();
    }
    return _runMutation(
      () => _cartRepository.setQuantity(
        line.id,
        quantity,
        mutationId: newCartMutationId(),
      ),
    );
  }

  /// Called only after both the design document and matching preview have
  /// been acknowledged by the store. A stable ID survives a failed retry.
  Future<bool> addDesign(ProductSummary product, CartLine line,
      {required String mutationId}) async {
    if (!line.hasDesign ||
        line.productId != product.id ||
        line.quantity < 1 ||
        line.quantity > 99 ||
        !product.variants.any((variant) => variant.id == line.variantId))
      return false;
    catalog[product.id] = product;
    final ownerId = _session.customer.value?.id;
    if (isAuthenticated && guestLines.isNotEmpty && !await mergeGuestLines())
      return false;
    if (_session.customer.value?.id != ownerId) return false;
    if (!isAuthenticated) {
      if (_session.persistsGuestIdentity) {
        try {
          final identity = await _session.guestDesignIdentity();
          if (identity == null || _session.isAuthenticated) return false;
          line = line.copyWith(guestIdentityId: identity);
        } catch (_) {
          guestDesignsUnavailable.value = true;
          return false;
        }
      }
      final index =
          guestLines.indexWhere((item) => item.lineKey == line.lineKey);
      if (index < 0) {
        guestLines.add(line);
      } else {
        guestLines[index] = line;
      }
      _recount();
      await _checkGuestDesigns();
      return _persistGuestLines();
    }
    return _runMutation(() {
      if (_session.customer.value?.id != ownerId) {
        throw const ApiException(ApiFailureKind.cancelled);
      }
      return _cartRepository.add(line, mutationId: mutationId);
    });
  }

  Future<bool> remove(CartLine line) async {
    if (!isAuthenticated || guestLines.isNotEmpty) {
      guestLines.removeWhere((item) => item.lineKey == line.lineKey);
      _recount();
      await _checkGuestDesigns();
      return _persistGuestLines();
    }
    return _runMutation(
      () => _cartRepository.remove(
        line.id,
        mutationId: newCartMutationId(),
      ),
    );
  }

  Future<bool> clear() async {
    if (!isAuthenticated || guestLines.isNotEmpty) {
      guestLines.clear();
      _recount();
      _pendingMergeId = null;
      _pendingMergeLines = null;
      if (_paidGuestPayment == null) {
        await _storage.removeValue(StorageKeys.guestCart);
      } else {
        await _persistGuestLines();
      }
      await _storage.removeValue(StorageKeys.guestCartMerge);
      guestDesignsUnavailable.value = false;
      if (!isAuthenticated) return true;
    }
    return _runMutation(
      () => _cartRepository.clear(mutationId: newCartMutationId()),
    );
  }

  /// Called after login. The same mutation id is reused after an uncertain
  /// failure so the backend can deduplicate the merge.
  Future<bool> mergeGuestLines() {
    final inFlight = _mergeInFlight;
    if (inFlight != null) return inFlight;
    final future = _mergeGuestLines();
    _mergeInFlight = future.whenComplete(() => _mergeInFlight = null);
    return _mergeInFlight!;
  }

  Future<bool> _mergeGuestLines() async {
    if (!isAuthenticated || guestLines.isEmpty) return true;
    _pendingMergeLines ??= guestLines.toList(growable: false);
    isMutating.value = true;
    error.value = null;
    try {
      final accountId = _session.customer.value!.id;
      final saved = _storage.readValue(StorageKeys.guestCartMerge);
      if (_pendingMergeId == null &&
          saved is Map &&
          saved['accountId'] == accountId &&
          saved['id'] is String &&
          RegExp(r'^cm_[a-f0-9-]{36}$').hasMatch(saved['id'])) {
        _pendingMergeId = saved['id'];
      }
      _pendingMergeId ??= newCartMutationId();
      if (!await _storage.writeValue(StorageKeys.guestCartMerge,
          {'id': _pendingMergeId, 'accountId': accountId})) {
        persistFailed.value = true;
        return false;
      }
      final result = await _cartRepository.merge(
        _pendingMergeLines!,
        mutationId: _pendingMergeId!,
      );
      if (_session.customer.value?.id != accountId) return false;
      accountLines.assignAll(result);
      hasLoadedAccount.value = true;
      guestLines.clear();
      _recount();
      _pendingMergeId = null;
      _pendingMergeLines = null;
      final removed = await _storage.removeValue(StorageKeys.guestCart);
      if (removed) await _storage.removeValue(StorageKeys.guestCartMerge);
      persistFailed.value = !removed;
      guestDesignsUnavailable.value = false;
      return true;
    } on ApiException catch (failure) {
      _applyError(failure);
      return false;
    } catch (_) {
      _applyError(const ApiException(ApiFailureKind.unknown));
      return false;
    } finally {
      isMutating.value = false;
    }
  }

  Future<void> _syncSession() async {
    if (!isAuthenticated) {
      accountLines.clear();
      hasLoadedAccount.value = false;
      _recount();
      _pendingMergeId = null;
      _pendingMergeLines = null;
      await _checkGuestDesigns();
      return;
    }
    if (guestLines.isNotEmpty) await mergeGuestLines();
    await refreshAccount();
  }

  Future<bool> _runMutation(Future<List<CartLine>> Function() operation) async {
    isMutating.value = true;
    error.value = null;
    try {
      return await _serial(() async {
        final result = await operation();
        accountLines.assignAll(result);
        hasLoadedAccount.value = true;
        _recount();
        return true;
      });
    } on ApiException catch (failure) {
      _applyError(failure);
      return false;
    } catch (_) {
      _applyError(const ApiException(ApiFailureKind.unknown));
      return false;
    } finally {
      isMutating.value = false;
    }
  }

  Future<T> _serial<T>(Future<T> Function() operation) {
    final next = _tail.then((_) => operation());
    _tail = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  /// Remove only the frozen purchase, retaining items added during payment.
  /// The paid marker shares the cart write so recovery cannot subtract twice.
  Future<bool> completeGuestPayment(
      String paymentId, List<CartLine> purchased) async {
    if (isAuthenticated) return false;
    if (_paidGuestPayment == paymentId) {
      return _paidGuestPaymentPersisted || await _persistGuestLines();
    }
    String identity(CartLine line) => jsonEncode({
          ...(line.toApiJson()..remove('quantity')),
          'guestIdentityId': line.guestIdentityId,
        });
    final quantities = <String, int>{};
    for (final line in purchased) {
      final key = identity(line);
      quantities[key] = (quantities[key] ?? 0) + line.quantity;
    }
    final next = <CartLine>[];
    for (final line in guestLines) {
      final key = identity(line);
      final paid = quantities[key] ?? 0;
      final removed = paid.clamp(0, line.quantity).toInt();
      quantities[key] = paid - removed;
      if (line.quantity > removed)
        next.add(line.copyWith(quantity: line.quantity - removed));
    }
    _paidGuestPayment = paymentId;
    _paidGuestPaymentPersisted = false;
    guestLines.assignAll(next);
    _recount();
    return _persistGuestLines();
  }

  void _applyError(ApiException failure) {
    error.value = failure;
    if (failure.kind == ApiFailureKind.unauthorized) {
      unawaited(_session.clearSession());
    }
  }

  void _loadGuestLines() {
    var raw = _storage.readValue(StorageKeys.guestCart);
    if (raw is Map &&
        raw['schemaVersion'] == 1 &&
        raw['paidPaymentId'] is String &&
        RegExp(r'^[a-f0-9-]{36}$').hasMatch(raw['paidPaymentId'])) {
      _paidGuestPayment = raw['paidPaymentId'];
      _paidGuestPaymentPersisted = true;
      raw = raw['lines'];
    }
    if (raw is! List) return;
    final parsed = <CartLine>[];
    for (final entry in raw) {
      final line = CartLine.tryParse(entry);
      if (line != null) {
        if (!line.hasDesign) {
          parsed.add(line);
        } else {
          final id = line.designSessionId;
          final revision = int.tryParse(line.designReference ?? '');
          if (id != null &&
              RegExp(r'^(cd_|ec_)[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$')
                  .hasMatch(id) &&
              revision != null &&
              revision > 0 &&
              (id.startsWith('cd_') &&
                      line.personalizationMode == 'full_custom' ||
                  id.startsWith('ec_') &&
                      line.personalizationMode == 'easy_customize')) {
            parsed.add(CartLine.tryParse({
              ...line.toStorageJson(),
              'previewUrl': id.startsWith('cd_')
                  ? '/api/store/customizations/$id/preview?revision=$revision'
                  : '/api/store/easy-customizations/$id/preview'
            })!);
          }
        }
      }
      if (parsed.length >= 50) break;
    }
    guestLines.assignAll(parsed);
    _recount();
  }

  Future<bool> _persistGuestLines() async {
    final payload =
        guestLines.map((line) => line.toStorageJson()).toList(growable: false);
    final marker = _paidGuestPayment;
    final saved = await _storage.writeValue(
        StorageKeys.guestCart,
        marker == null
            ? payload
            : {'schemaVersion': 1, 'paidPaymentId': marker, 'lines': payload});
    if (saved && marker == _paidGuestPayment) _paidGuestPaymentPersisted = true;
    persistFailed.value = !saved;
    return saved;
  }
}
