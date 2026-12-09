import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../data/models/cart_line.dart';
import '../../data/models/pending_payment.dart';
import '../../data/models/payment_return.dart';
import '../../data/models/store_order.dart';
import '../../data/repositories/checkout_payment_repository.dart';
import '../../data/repositories/order_repository.dart';
import '../network/api_exception.dart';
import '../storage/secure_session_store.dart';
import '../storage/storage_keys.dart';
import '../storage/storage_service.dart';
import '../utils/ids.dart';
import 'cart_service.dart';
import 'order_access_service.dart';
import 'payment_browser.dart';
import 'session_service.dart';

typedef PaymentStoreFactory = SecureSessionStore Function(String owner);

enum PaymentPhase {
  idle,
  awaiting,
  opening,
  checking,
  processing,
  paid,
  expired,
  error
}

class CheckoutPaymentService extends GetxService with WidgetsBindingObserver {
  CheckoutPaymentService(
      {required this.orders,
      required this.repository,
      required this.session,
      required this.cart,
      required this.storage,
      required this.orderAccess,
      required this.browser,
      this.storeFactory,
      this.apiOrigin,
      this.onReturn,
      this.browserPollInterval = const Duration(seconds: 3),
      this.pollInterval = const Duration(seconds: 2)});
  final OrderRepository orders;
  final CheckoutPaymentRepository repository;
  final SessionService session;
  final CartService cart;
  final StorageService storage;
  final OrderAccessService orderAccess;
  final PaymentBrowser browser;
  final PaymentStoreFactory? storeFactory;
  final Duration pollInterval;
  final Duration browserPollInterval;
  final Uri? apiOrigin;
  final void Function(String orderNo)? onReturn;
  StreamSubscription<PaymentBrowserReturn>? _returns;

  final active = Rxn<PendingPayment>();
  final order = Rxn<StoreOrder>();
  final phase = PaymentPhase.idle.obs;
  final error = Rxn<ApiException>();
  final isLoading = false.obs;
  final stripeEnabled = false.obs;
  Worker? _sessionWorker;
  String? _owner;
  int _generation = 0;
  Future<void>? _activating;
  Future<void>? _checking;
  Timer? _timer;
  bool _browserOpen = false;
  bool _pollingBrowser = false;
  bool _paused = false;
  bool _loaded = false;

  String get currentOwner => session.customer.value == null
      ? 'guest'
      : 'customer:${session.customer.value!.id}';
  bool get hasPending =>
      active.value != null &&
      phase.value != PaymentPhase.paid &&
      phase.value != PaymentPhase.expired;
  bool get busy =>
      isLoading.value ||
      phase.value == PaymentPhase.opening ||
      phase.value == PaymentPhase.checking;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _returns =
        browser.returns.listen((event) => unawaited(_handleReturn(event)));
    unawaited(() async {
      try {
        final event = await browser.takeInitialReturn();
        if (event != null) await _handleReturn(event);
      } catch (_) {/* No initial callback is also valid. */}
    }());
    _sessionWorker = everAll([session.customer, session.isRestoring], (_) {
      if (!session.isRestoring.value) unawaited(_activate());
    });
    if (!session.isRestoring.value) unawaited(_activate());
  }

  Future<void> loadConfig() async {
    try {
      stripeEnabled.value = await repository.stripeEnabled();
    } catch (_) {/* The actual order response remains authoritative. */}
  }

  Future<void> ensureReady() async {
    if (session.isRestoring.value) await session.restore();
    await _activate();
    if (error.value != null && !_loaded) throw error.value!;
  }

  Future<void> _activate() async {
    if (session.isRestoring.value) return;
    final owner = currentOwner;
    if (_owner == owner && _activating != null) return _activating;
    if (_owner == owner && _loaded) return;
    _owner = owner;
    final generation = ++_generation;
    _checking = null;
    _timer?.cancel();
    _browserOpen = false;
    _pollingBrowser = false;
    unawaited(browser.close().catchError((_) {}));
    active.value = null;
    order.value = null;
    phase.value = PaymentPhase.idle;
    error.value = null;
    _loaded = false;
    isLoading.value = true;
    final future = () async {
      try {
        final raw = await storeFactory
            ?.call(owner)
            .read()
            .timeout(const Duration(seconds: 3));
        if (generation != _generation) return;
        final restored = raw == null ? null : PendingPayment.decode(raw, owner);
        _loaded = true;
        active.value = restored;
        if (restored != null) {
          orderAccess.remember(restored.orderNo, restored.accessToken);
          phase.value = PaymentPhase.awaiting;
        }
      } catch (_) {
        if (generation == _generation) {
          error.value = const ApiException(ApiFailureKind.unknown);
          phase.value = PaymentPhase.error;
        }
      } finally {
        if (generation == _generation) isLoading.value = false;
      }
    }();
    _activating = future;
    try {
      await future;
    } finally {
      if (identical(_activating, future)) _activating = null;
    }
  }

  Future<void> begin(
      OrderCreated created, List<CartLine> guestCart, String owner) async {
    await ensureReady();
    if (owner != currentOwner || owner != _owner)
      throw const ApiException(ApiFailureKind.cancelled);
    if (created.order.paymentStatus != OrderPaymentStatus.pending ||
        created.checkoutUrl == null ||
        storeFactory == null) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    if (hasPending) {
      if (active.value!.orderNo != created.order.orderNo)
        throw const ApiException(ApiFailureKind.conflict);
      return;
    }
    final generation = _generation;
    final record = PendingPayment(
        id: uuidV4(),
        owner: owner,
        orderNo: created.order.orderNo,
        accessToken: created.accessToken,
        url: created.checkoutUrl!,
        sessionId: created.checkoutSessionId,
        returnState: created.checkoutReturnState);
    if (owner == 'guest' &&
        !await storage.writeValue(StorageKeys.paymentCart, {
          'id': record.id,
          'lines': guestCart.map((line) => line.toStorageJson()).toList()
        })) {
      throw const ApiException(ApiFailureKind.unknown);
    }
    await storeFactory!(owner).write(record.encode());
    if (generation != _generation || owner != currentOwner)
      throw const ApiException(ApiFailureKind.cancelled);
    active.value = record;
    order.value = created.order;
    orderAccess.remember(record.orderNo, record.accessToken);
    error.value = null;
    phase.value = PaymentPhase.awaiting;
  }

  bool _current(PendingPayment record, int generation) =>
      generation == _generation &&
      active.value?.id == record.id &&
      currentOwner == record.owner;

  Future<void> open() async {
    try {
      await ensureReady();
    } catch (_) {
      return;
    }
    final record = active.value;
    if (record == null || !hasPending || busy || _browserOpen) return;
    final generation = _generation;
    await check(attempts: 1);
    if (!_current(record, generation) ||
        _browserOpen ||
        !hasPending ||
        error.value != null ||
        order.value?.paymentStatus != OrderPaymentStatus.pending) return;
    error.value = null;
    phase.value = PaymentPhase.opening;
    _browserOpen = true;
    try {
      await browser.open(record.url, appReturn: record.returnState != null,
          onClosed: () {
        if (!_current(record, generation) || !_browserOpen) return;
        _browserOpen = false;
        _timer?.cancel();
        if (hasPending) unawaited(check(cancel: true));
      });
      if (_current(record, generation) && _browserOpen) {
        phase.value = PaymentPhase.awaiting;
        // Full-screen Safari hides Flutter and sends it a paused lifecycle
        // event even while Safari remains active. Query the native window.
        _timer?.cancel();
        _timer = Timer.periodic(browserPollInterval, (_) {
          unawaited(_pollBrowser(record, generation));
        });
      }
    } catch (_) {
      if (_current(record, generation)) {
        _browserOpen = false;
        error.value = const ApiException(ApiFailureKind.network);
        phase.value = PaymentPhase.error;
      }
    }
  }

  Future<void> _pollBrowser(PendingPayment record, int generation) async {
    if (!_current(record, generation) ||
        !_browserOpen ||
        _checking != null ||
        _pollingBrowser) return;
    _pollingBrowser = true;
    try {
      final visible = await browser
          .isForeground()
          .timeout(const Duration(seconds: 1), onTimeout: () => false);
      if (visible && _current(record, generation) && _browserOpen) {
        await check(attempts: 1, confirmSession: false);
      }
    } catch (_) {
      // A visibility query failure is retried; it is never a payment result.
    } finally {
      if (generation == _generation) _pollingBrowser = false;
    }
  }

  Future<void> _handleReturn(PaymentBrowserReturn event) async {
    final returned = PaymentReturn.tryParse(event.url, apiOrigin: apiOrigin);
    try {
      if (!_loaded || _owner != currentOwner) await ensureReady();
    } catch (_) {
      return;
    }
    final record = active.value;
    if (returned == null ||
        record == null ||
        !hasPending ||
        record.owner != currentOwner ||
        record.returnState != returned.state ||
        record.orderNo != returned.orderNo ||
        record.sessionId == null ||
        returned.sessionId != null && record.sessionId != returned.sessionId) {
      if (event.browserClosed && record != null && hasPending) {
        _browserOpen = false;
        _timer?.cancel();
        error.value = const ApiException(ApiFailureKind.invalidResponse);
        phase.value = PaymentPhase.error;
      }
      return;
    }
    _browserOpen = false;
    _timer?.cancel();
    final generation = _generation;
    await browser.close().catchError((_) {});
    if (!_current(record, generation)) return;
    onReturn?.call(record.orderNo);
    final running = _checking;
    if (running != null) await running;
    if (!_current(record, generation) || !hasPending) return;
    final future = _check(record, generation, returned.cancelled, 6, true);
    _checking = future;
    try {
      await future;
    } finally {
      if (identical(_checking, future)) _checking = null;
    }
  }

  Future<void> check(
      {bool cancel = false,
      int attempts = 6,
      bool confirmSession = true}) async {
    if (_checking != null) {
      await _checking;
      if (!hasPending || !cancel && !confirmSession) return;
    }
    final future = () async {
      try {
        await ensureReady();
      } catch (_) {
        return;
      }
      final record = active.value;
      if (record == null || !hasPending) return;
      await _check(record, _generation, cancel, attempts, confirmSession);
    }();
    _checking = future;
    try {
      await future;
    } finally {
      if (identical(_checking, future)) _checking = null;
    }
  }

  Future<void> _check(PendingPayment record, int generation, bool cancel,
      int attempts, bool confirmSession) async {
    error.value = null;
    phase.value = PaymentPhase.checking;
    try {
      // The cancel endpoint first reads Stripe; a completed payment wins.
      if (cancel)
        await repository.cancel(record.orderNo, record.accessToken);
      else if (confirmSession && record.sessionId != null) {
        final confirmation = await repository.confirm(
            record.sessionId!, record.orderNo, record.accessToken);
        if (!_current(record, generation)) return;
        if (confirmation.orderNo != record.orderNo)
          throw const ApiException(ApiFailureKind.invalidResponse);
      }
      for (var i = 0; i < attempts; i++) {
        if (!_current(record, generation)) return;
        final latest = await orders.fetchOrder(record.orderNo,
            accessToken: record.accessToken);
        if (!_current(record, generation)) return;
        if (latest.orderNo != record.orderNo)
          throw const ApiException(ApiFailureKind.invalidResponse);
        order.value = latest;
        if (latest.paymentStatus == OrderPaymentStatus.paid) {
          await _complete(record, generation, paid: true);
          return;
        }
        if (latest.paymentStatus == OrderPaymentStatus.expired) {
          await _complete(record, generation, paid: false);
          return;
        }
        if (latest.paymentStatus != OrderPaymentStatus.pending)
          throw const ApiException(ApiFailureKind.invalidResponse);
        if (i + 1 < attempts && !_paused)
          await Future<void>.delayed(pollInterval);
        else
          break;
      }
      if (_current(record, generation)) phase.value = PaymentPhase.processing;
    } on ApiException catch (failure) {
      if (_current(record, generation)) {
        error.value = failure;
        phase.value = PaymentPhase.error;
      }
    } catch (_) {
      if (_current(record, generation)) {
        error.value = const ApiException(ApiFailureKind.unknown);
        phase.value = PaymentPhase.error;
      }
    }
  }

  Future<void> _complete(PendingPayment record, int generation,
      {required bool paid}) async {
    if (!_current(record, generation)) return;
    if (paid) {
      if (record.owner == 'guest') {
        final raw = storage.readValue(StorageKeys.paymentCart);
        if (raw is! Map || raw['id'] != record.id || raw['lines'] is! List) {
          throw const ApiException(ApiFailureKind.invalidResponse);
        }
        final lines = (raw['lines'] as List).map(CartLine.tryParse).toList();
        if (lines.any((line) => line == null) ||
            !await cart.completeGuestPayment(
                record.id, lines.cast<CartLine>())) {
          throw const ApiException(ApiFailureKind.unknown);
        }
      } else {
        await cart.refreshAccount();
        if (cart.error.value != null) throw cart.error.value!;
      }
    }
    if (!_current(record, generation)) return;
    await storeFactory!(record.owner).delete();
    if (!_current(record, generation)) return;
    if (record.owner == 'guest')
      await storage.removeValue(StorageKeys.paymentCart);
    if (!_current(record, generation)) return;
    _timer?.cancel();
    _browserOpen = false;
    await browser.close().catchError((_) {});
    if (_current(record, generation))
      phase.value = paid ? PaymentPhase.paid : PaymentPhase.expired;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _paused =
        state == AppLifecycleState.paused || state == AppLifecycleState.hidden;
    if (state == AppLifecycleState.resumed && hasPending) unawaited(check());
  }

  Future<void> forgetDeletedAccount(String customerId) async {
    final owner = 'customer:$customerId';
    if (_owner == owner) {
      _generation++;
      _timer?.cancel();
      _checking = null;
      _activating = null;
      _browserOpen = false;
      _pollingBrowser = false;
      active.value = null;
      order.value = null;
      phase.value = PaymentPhase.idle;
      error.value = null;
      isLoading.value = false;
      await browser.close().catchError((_) {});
    }
    await storeFactory?.call(owner).delete();
  }

  @override
  void onClose() {
    _generation++;
    _timer?.cancel();
    _sessionWorker?.dispose();
    unawaited(_returns?.cancel());
    WidgetsBinding.instance.removeObserver(this);
    unawaited(browser.close().catchError((_) {}));
    super.onClose();
  }
}
