import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/network/session_transport.dart';
import 'package:printine/app/core/services/cart_service.dart';
import 'package:printine/app/core/services/checkout_payment_service.dart';
import 'package:printine/app/core/services/order_access_service.dart';
import 'package:printine/app/core/services/payment_browser.dart';
import 'package:printine/app/core/services/session_service.dart';
import 'package:printine/app/core/storage/secure_session_store.dart';
import 'package:printine/app/core/storage/storage_keys.dart';
import 'package:printine/app/core/storage/storage_service.dart';
import 'package:printine/app/data/models/address.dart';
import 'package:printine/app/data/models/cart_line.dart';
import 'package:printine/app/data/models/pending_payment.dart';
import 'package:printine/app/data/models/payment_return.dart';
import 'package:printine/app/data/models/store_order.dart';
import 'package:printine/app/data/repositories/checkout_payment_repository.dart';
import 'package:printine/app/modules/checkout/checkout_controller.dart';

import '../../support/fake_catalog_repository.dart';
import '../../support/fake_preferences_backend.dart';
import '../../support/fake_repositories.dart';
import '../../support/fixtures.dart';

const address = Address(
    id: '',
    firstName: 'Alex',
    lastName: 'M',
    phone: '1234567890',
    country: 'US',
    address1: '42 Lane',
    address2: '',
    city: 'Portland',
    state: 'OR',
    postal: '97205',
    isDefault: false);
const line = CartLine(
    id: 'g1', productId: 'prd_tote', variantId: 'var_natural', quantity: 2);
const paymentId = '00000000-0000-4000-8000-000000000001';
final checkoutUrl =
    Uri.parse('https://checkout.stripe.com/c/pay/cs_test_fixture#secret');

StoreOrder orderWith(OrderPaymentStatus status) => StoreOrder(
    orderNo: 'P12345678',
    email: 'a@example.com',
    date: '',
    status: 'Order confirmed',
    shippingMethod: 'Standard',
    items: const [],
    subtotalMinor: 3600,
    shippingMinor: 600,
    totalMinor: 4200,
    address: address,
    fulfillments: const [],
    timeline: const [],
    paymentStatus: status);

class SecureMemory implements SecureSessionStore {
  String? value;
  bool failWrite = false, failDelete = false;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String raw) async {
    if (failWrite) throw StateError('write');
    value = raw;
  }

  @override
  Future<void> delete() async {
    if (failDelete) throw StateError('delete');
    value = null;
  }
}

class BrowserFake implements PaymentBrowser {
  final returnEvents =
      StreamController<PaymentBrowserReturn>.broadcast(sync: true);
  PaymentBrowserReturn? initialReturn;
  bool? lastAppReturn;
  @override
  Stream<PaymentBrowserReturn> get returns => returnEvents.stream;
  @override
  Future<PaymentBrowserReturn?> takeInitialReturn() async {
    final value = initialReturn;
    initialReturn = null;
    return value;
  }

  int opens = 0, closes = 0;
  void Function()? dismissed;
  bool fail = false;
  Future<void> Function()? closing;
  bool foreground = true;
  int visibilityChecks = 0;
  void Function()? onVisibility;
  @override
  Future<bool> isForeground() async {
    visibilityChecks++;
    onVisibility?.call();
    return foreground;
  }

  @override
  Future<void> open(Uri url,
      {required void Function() onClosed, bool appReturn = false}) async {
    if (fail) throw StateError('browser unavailable');
    opens++;
    lastAppReturn = appReturn;
    dismissed = onClosed;
  }

  @override
  Future<void> close() async {
    closes++;
    dismissed = null;
    await closing?.call();
  }
}

class PaymentsFake implements CheckoutPaymentRepository {
  int cancellations = 0;
  Future<OrderPaymentStatus> Function()? cancelling;
  int confirmations = 0;
  Future<PaymentConfirmation> Function()? confirming;
  @override
  Future<PaymentConfirmation> confirm(
      String sessionId, String orderNo, String accessToken) async {
    confirmations++;
    expect(sessionId, 'cs_test_session0001');
    expect(orderNo, 'P12345678');
    expect(accessToken, 'gst_fixture');
    return confirming == null
        ? const PaymentConfirmation(orderNo: 'P12345678', paid: false)
        : confirming!();
  }

  @override
  Future<bool> stripeEnabled() async => true;
  @override
  Future<OrderPaymentStatus> cancel(String number, String token) async {
    expect(number, 'P12345678');
    expect(token, 'gst_fixture');
    cancellations++;
    return cancelling == null ? OrderPaymentStatus.expired : cancelling!();
  }
}

class OrdersFake extends FakeOrderRepository {
  StoreOrder latest = orderWith(OrderPaymentStatus.pending);
  int reads = 0;
  final requests = <CheckoutRequest>[];
  Future<StoreOrder> Function()? fetching;
  bool loseFirstResponse = false;
  @override
  Future<StoreOrder> fetchOrder(String number, {String? accessToken}) async {
    expect(number, 'P12345678');
    expect(accessToken, isNotEmpty);
    reads++;
    return fetching == null ? latest : fetching!();
  }

  @override
  Future<OrderCreated> createOrder(CheckoutRequest request) async {
    requests.add(request);
    if (loseFirstResponse && requests.length == 1)
      throw const ApiException(ApiFailureKind.network);
    return OrderCreated(
        order: latest, accessToken: 'gst_fixture', checkoutUrl: checkoutUrl);
  }
}

class Harness {
  final backend = FakePreferencesBackend();
  late final storage = StorageService(backend);
  final account = FakeAccountRepository();
  late final session = SessionService(account, SessionTransport());
  final stores = <String, SecureMemory>{};
  final orders = OrdersFake();
  final repository = PaymentsFake();
  final browser = BrowserFake();
  final access = OrderAccessService();
  final accountCart = FakeCartRepository();
  late final cart = CartService(
      cartRepository: accountCart,
      catalogRepository: FakeCatalogRepository(products: testProducts),
      session: session,
      storage: storage);
  late CheckoutPaymentService payment;
  Future<void> init() async {
    await storage.init();
    await storage.writeValue(StorageKeys.guestCart, [line.toStorageJson()]);
    session.isRestoring.value = false;
    cart.onInit();
    payment = newService();
    payment.onInit();
    await payment.ensureReady();
  }

  CheckoutPaymentService newService(
          {Duration browserPollInterval = const Duration(seconds: 3),
          void Function(String)? onReturn}) =>
      CheckoutPaymentService(
          orders: orders,
          repository: repository,
          session: session,
          cart: cart,
          storage: storage,
          orderAccess: access,
          browser: browser,
          apiOrigin: Uri.parse('https://test.printine.dev'),
          onReturn: onReturn,
          pollInterval: Duration.zero,
          browserPollInterval: browserPollInterval,
          storeFactory: (owner) => stores.putIfAbsent(owner, SecureMemory.new));
  Future<void> begin() => payment.begin(
      OrderCreated(
          order: orders.latest,
          accessToken: 'gst_fixture',
          checkoutUrl: checkoutUrl),
      [line],
      payment.currentOwner);
  void dispose() {
    payment.onClose();
    cart.onClose();
    session.onClose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Harness h;
  setUp(() async {
    h = Harness();
    await h.init();
  });
  tearDown(() {
    h.dispose();
    Get.reset();
  });

  test('pending handoff persists securely and never clears the bag', () async {
    await h.begin();
    expect(h.payment.phase.value, PaymentPhase.awaiting);
    expect(h.cart.itemCount.value, 2);
    expect(h.stores['guest']!.value, contains('gst_fixture'));
    expect(jsonEncode(h.backend.values), isNot(contains('gst_fixture')));
    expect(
        jsonEncode(h.backend.values), isNot(contains('checkout.stripe.com')));
    await Future.wait([h.payment.open(), h.payment.open()]);
    expect(h.browser.opens, 1);
    expect(h.cart.itemCount.value, 2);
  });
  test(
      'account deletion erases only that account payment record, preserving the guest bag',
      () async {
    await h.begin();
    final guestRecord = h.stores['guest']!.value;
    final oldAccount =
        h.stores.putIfAbsent('customer:cus_test', SecureMemory.new);
    oldAccount.value = 'account payment secret';
    await h.payment.forgetDeletedAccount('cus_test');
    expect(oldAccount.value, isNull);
    expect(h.stores['guest']!.value, guestRecord);
    expect(h.cart.guestLines, isNotEmpty);
    expect(h.payment.active.value?.owner, 'guest');
  });
  test('paid status removes only the purchased quantity and refreshes count',
      () async {
    await h.begin();
    h.cart.guestLines.assignAll([
      line.copyWith(quantity: 5),
      const CartLine(id: 'new', productId: 'p2', variantId: 'v2', quantity: 1)
    ]);
    h.orders.latest = orderWith(OrderPaymentStatus.paid);
    await h.payment.check();
    expect(h.payment.phase.value, PaymentPhase.paid);
    expect(h.cart.lines.map((e) => e.quantity), [3, 1]);
    expect(h.cart.itemCount.value, 4);
    expect(h.stores['guest']!.value, isNull);
    expect(h.backend.values[StorageKeys.paymentCart], isNull);
  });

  test('foreground Safari confirms and closes even when Flutter is paused',
      () async {
    h.payment.onClose();
    h.payment =
        h.newService(browserPollInterval: const Duration(milliseconds: 5));
    h.payment.onInit();
    await h.payment.ensureReady();
    await h.begin();
    await h.payment.open();
    h.payment.didChangeAppLifecycleState(AppLifecycleState.paused);
    final paid = Completer<void>();
    final worker = ever(h.payment.phase, (phase) {
      if (phase == PaymentPhase.paid && !paid.isCompleted) paid.complete();
    });
    try {
      h.orders.latest = orderWith(OrderPaymentStatus.paid);
      await paid.future.timeout(const Duration(seconds: 2));
      expect(h.cart.isEmpty, isTrue);
      expect(h.browser.dismissed, isNull);
      expect(h.payment.hasPending, isFalse);
      expect(h.repository.cancellations, 0);
    } finally {
      worker.dispose();
    }
  });

  test('a truly backgrounded payment does not poll until Safari is active',
      () async {
    h.payment.onClose();
    h.payment =
        h.newService(browserPollInterval: const Duration(milliseconds: 5));
    h.payment.onInit();
    await h.payment.ensureReady();
    await h.begin();
    h.browser.foreground = false;
    final observed = Completer<void>();
    h.browser.onVisibility = () {
      if (h.browser.visibilityChecks >= 3 && !observed.isCompleted)
        observed.complete();
    };
    await h.payment.open();
    h.payment.didChangeAppLifecycleState(AppLifecycleState.paused);
    h.orders.latest = orderWith(OrderPaymentStatus.paid);
    await observed.future.timeout(const Duration(seconds: 2));
    expect(h.orders.reads, 1,
        reason: 'Only the pre-browser order read may run');
    expect(h.cart.itemCount.value, 2);
    final paid = Completer<void>();
    final worker = ever(h.payment.phase, (phase) {
      if (phase == PaymentPhase.paid && !paid.isCompleted) paid.complete();
    });
    try {
      h.browser.foreground = true;
      await paid.future.timeout(const Duration(seconds: 2));
      expect(h.payment.phase.value, PaymentPhase.paid);
    } finally {
      worker.dispose();
    }
  });
  test('browser dismissal expires through the server and preserves the bag',
      () async {
    await h.begin();
    await h.payment.open();
    h.repository.cancelling = () async {
      h.orders.latest = orderWith(OrderPaymentStatus.expired);
      return OrderPaymentStatus.expired;
    };
    h.browser.dismissed!();
    await h.payment.check();
    expect(h.repository.cancellations, 1);
    expect(h.payment.phase.value, PaymentPhase.expired);
    expect(h.cart.itemCount.value, 2);
    expect(h.stores['guest']!.value, isNull);
  });
  test('a paid server response wins over cancellation', () async {
    await h.begin();
    h.repository.cancelling = () async {
      h.orders.latest = orderWith(OrderPaymentStatus.paid);
      return OrderPaymentStatus.paid;
    };
    await h.payment.check(cancel: true);
    expect(h.payment.phase.value, PaymentPhase.paid);
    expect(h.cart.isEmpty, isTrue);
  });
  test('processing and network failures retain pending recovery and bag',
      () async {
    await h.begin();
    await h.payment.check();
    expect(h.orders.reads, 6);
    expect(h.payment.phase.value, PaymentPhase.processing);
    h.orders.fetching =
        () async => throw const ApiException(ApiFailureKind.network);
    await h.payment.check();
    expect(h.payment.phase.value, PaymentPhase.error);
    expect(h.payment.hasPending, isTrue);
    expect(h.cart.itemCount.value, 2);
    expect(h.stores['guest']!.value, isNotNull);
  });
  test('process restart restores own encrypted order without opening browser',
      () async {
    await h.begin();
    final id = h.payment.active.value!.id;
    h.payment.onClose();
    h.access.clear();
    h.payment = h.newService();
    h.payment.onInit();
    await h.payment.ensureReady();
    expect(h.payment.active.value!.id, id);
    expect(h.access.tokenFor('P12345678'), 'gst_fixture');
    expect(h.browser.opens, 0);
    h.orders.latest = orderWith(OrderPaymentStatus.paid);
    await h.payment.check();
    expect(h.cart.isEmpty, isTrue);
  });
  test('failed secure writes never open browser or clear bag', () async {
    h.stores['guest']!.failWrite = true;
    await expectLater(h.begin(), throwsStateError);
    expect(h.payment.active.value, isNull);
    expect(h.browser.opens, 0);
    expect(h.cart.itemCount.value, 2);
  });
  test('cart persistence failure retries without subtracting twice', () async {
    await h.begin();
    h.cart.guestLines.assignAll([line.copyWith(quantity: 5)]);
    h.backend.failWriteKeys.add(StorageKeys.guestCart);
    h.orders.latest = orderWith(OrderPaymentStatus.paid);
    await h.payment.check();
    expect(h.payment.phase.value, PaymentPhase.error);
    expect(h.cart.itemCount.value, 3);
    expect(h.stores['guest']!.value, isNotNull);
    h.backend.failWriteKeys.clear();
    await h.payment.check();
    expect(h.payment.phase.value, PaymentPhase.paid);
    expect(h.cart.itemCount.value, 3);
  });
  test('secure cleanup failure and cold cart restore cannot subtract twice',
      () async {
    await h.begin();
    h.cart.guestLines.assignAll([line.copyWith(quantity: 5)]);
    h.stores['guest']!.failDelete = true;
    h.orders.latest = orderWith(OrderPaymentStatus.paid);
    await h.payment.check();
    expect(h.payment.phase.value, PaymentPhase.error);
    final restored = CartService(
        cartRepository: FakeCartRepository(),
        catalogRepository: FakeCatalogRepository(products: testProducts),
        session: h.session,
        storage: h.storage)
      ..onInit();
    expect(restored.itemCount.value, 3);
    expect(
        await restored.completeGuestPayment(h.payment.active.value!.id, [line]),
        isTrue);
    expect(restored.itemCount.value, 3);
    restored.onClose();
    h.stores['guest']!.failDelete = false;
    await h.payment.check();
    expect(h.payment.phase.value, PaymentPhase.paid);
    expect(h.cart.itemCount.value, 3);
  });
  test('revised designs are retained after an older revision is paid',
      () async {
    const original = CartLine(
        id: 'design',
        productId: 'p',
        variantId: 'v',
        quantity: 1,
        personalizationMode: 'easy_customize',
        designSessionId: 'ec_00000000-0000-4000-8000-000000000001',
        designReference: '1');
    const revised = CartLine(
        id: 'design',
        productId: 'p',
        variantId: 'v',
        quantity: 1,
        personalizationMode: 'easy_customize',
        designSessionId: 'ec_00000000-0000-4000-8000-000000000001',
        designReference: '2');
    h.cart.guestLines.assignAll([revised]);
    expect(await h.cart.completeGuestPayment(paymentId, [original]), isTrue);
    expect(h.cart.lines.single.designReference, '2');
  });
  test('account switch discards stale result and isolates persisted order',
      () async {
    await h.begin();
    final result = Completer<StoreOrder>();
    h.orders.fetching = () => result.future;
    final checking = h.payment.check();
    await Future<void>.delayed(Duration.zero);
    h.session.customer.value = h.account.customer;
    await h.payment.ensureReady();
    result.complete(orderWith(OrderPaymentStatus.paid));
    await checking;
    expect(h.payment.active.value, isNull);
    expect(h.stores['guest']!.value, isNotNull);
    h.session.customer.value = null;
    await h.payment.ensureReady();
    expect(h.payment.active.value!.owner, 'guest');
  });
  test('paid account checkout refreshes the server cart instead of guest clear',
      () async {
    h.session.customer.value = h.account.customer;
    await h.payment.ensureReady();
    await h.cart.mergeGuestLines();
    await h.begin();
    // Stripe settlement clears the server's bag. The app only re-fetches it.
    h.accountCart.lines.clear();
    h.orders.latest = orderWith(OrderPaymentStatus.paid);
    await h.payment.check();
    expect(h.payment.phase.value, PaymentPhase.paid);
    expect(h.cart.hasLoadedAccount.value, isTrue);
    expect(h.stores[h.payment.currentOwner]!.value, isNull);
    expect(h.cart.isEmpty, isTrue);
  });
  test('checkout retries a lost create response with identical frozen request',
      () async {
    final controller = CheckoutController(
        cart: h.cart,
        session: h.session,
        addressRepository: FakeAddressRepository(),
        shippingRepository: FakeShippingRepository(),
        orderRepository: h.orders,
        orderAccess: h.access,
        payments: h.payment);
    controller.email.text = 'a@example.com';
    controller.applyAddress(address);
    await controller.requestQuotes();
    h.orders.loseFirstResponse = true;
    expect(await controller.placeOrder(), isFalse);
    controller.email.text = 'changed@example.com';
    controller.address1.text = 'A different address';
    expect(controller.reviewEmail, 'a@example.com');
    expect(controller.reviewAddress!.address1, '42 Lane');
    expect(controller.reviewLines.single.quantity, 2);
    expect(controller.reviewSubtotalMinor, 1800);
    expect(controller.isSubmissionFrozen.value, isTrue);
    expect(await controller.placeOrder(), isTrue);
    expect(h.orders.requests, hasLength(2));
    expect(h.orders.requests[0].toJson(), h.orders.requests[1].toJson());
    expect(h.orders.requests.first.toJson()['paymentReturn'], {
      'version': 1,
      'state': h.orders.requests.first.paymentReturnState,
    });
    expect(h.orders.requests.first.paymentReturnState,
        matches(RegExp(r'^[a-f0-9-]{36}$')));
    expect(controller.pendingPaymentOrderNo.value, 'P12345678');
    expect(controller.createdOrder.value, isNull);
    expect(h.cart.itemCount.value, 2);
    controller.onClose();
  });
  test('encrypted recovery rejects wrong owner and hostile checkout URL', () {
    final record = PendingPayment(
        id: paymentId,
        owner: 'guest',
        orderNo: 'P12345678',
        accessToken: 'gst_fixture',
        url: checkoutUrl);
    expect(PendingPayment.decode(record.encode(), 'guest').url, checkoutUrl);
    expect(() => PendingPayment.decode(record.encode(), 'customer:other'),
        throwsFormatException);
    expect(
        () => PendingPayment.decode(
            record.encode().replaceAll(
                'checkout.stripe.com', 'checkout.stripe.com.evil.example'),
            'guest'),
        throwsFormatException);
  });
}
