import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/services/checkout_payment_service.dart';
import 'package:printine/app/core/services/payment_browser.dart';
import 'package:printine/app/data/models/payment_return.dart';
import 'package:printine/app/data/models/pending_payment.dart';
import 'package:printine/app/data/models/store_order.dart';

import 'payment_test.dart'
    show Harness, checkoutUrl, line, orderWith, paymentId;

const state = '00000000-0000-4000-8000-000000000009';
const sessionId = 'cs_test_session0001';
Uri callback(
        {String result = 'success',
        String nonce = state,
        String order = 'P12345678',
        String? session = sessionId}) =>
    Uri(
        scheme: 'com.printine.index',
        host: 'checkout',
        path: '/$result',
        queryParameters: {
          'state': nonce,
          'order': order,
          if (session != null) 'session_id': session,
        });

Future<void> beginNative(Harness h) => h.payment.begin(
    OrderCreated(
        order: h.orders.latest,
        accessToken: 'gst_fixture',
        checkoutUrl: checkoutUrl,
        checkoutSessionId: sessionId,
        checkoutReturnState: state),
    [line],
    'guest');

Future<void> emitAndWait(Harness h, Uri uri, PaymentPhase expected,
    {bool browserClosed = false}) async {
  final done = Completer<void>();
  final worker = ever(h.payment.phase, (value) {
    if (value == expected && !done.isCompleted) done.complete();
  });
  try {
    h.browser.returnEvents
        .add(PaymentBrowserReturn(uri, browserClosed: browserClosed));
    await done.future.timeout(const Duration(seconds: 2));
  } finally {
    worker.dispose();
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

  test(
      'success return confirms the saved session, updates the bag, and requests the App route',
      () async {
    final routes = <String>[];
    h.payment.onClose();
    h.payment = h.newService(onReturn: routes.add);
    h.payment.onInit();
    await h.payment.ensureReady();
    await beginNative(h);
    await h.payment.open();
    expect(h.browser.lastAppReturn, isTrue);
    h.repository.confirmations = 0;
    h.repository.confirming = () async {
      h.orders.latest = orderWith(OrderPaymentStatus.paid);
      return const PaymentConfirmation(orderNo: 'P12345678', paid: true);
    };
    await emitAndWait(h, callback(), PaymentPhase.paid);
    expect(h.repository.confirmations, 1);
    expect(routes, ['P12345678']);
    expect(h.cart.isEmpty, isTrue);
    expect(h.orders.requests, isEmpty);
    expect(h.stores['guest']!.value, isNull);
  });

  test(
      'a success URL does not clear the bag while the server still reports pending',
      () async {
    await beginNative(h);
    h.repository.confirming =
        () async => const PaymentConfirmation(orderNo: 'P12345678', paid: true);
    await emitAndWait(h, callback(), PaymentPhase.processing);
    expect(h.repository.confirmations, 1);
    expect(h.cart.itemCount.value, 2);
    expect(h.payment.hasPending, isTrue);
  });

  test('cancel return verifies expiry and retains the bag', () async {
    await beginNative(h);
    h.repository.cancelling = () async {
      h.orders.latest = orderWith(OrderPaymentStatus.expired);
      return OrderPaymentStatus.expired;
    };
    await emitAndWait(
        h, callback(result: 'cancel', session: null), PaymentPhase.expired);
    expect(h.repository.cancellations, 1);
    expect(h.repository.confirmations, 0);
    expect(h.cart.itemCount.value, 2);
  });

  test(
      'spoofed states, sessions, orders, and foreign HTTPS returns do not confirm anything',
      () async {
    await beginNative(h);
    for (final uri in [
      callback(nonce: paymentId),
      callback(session: 'cs_test_another0001'),
      callback(order: 'POTHER0001'),
      Uri.parse(
          'https://evil.example/api/store/checkout/app-return?result=success&state=$state&order=P12345678&session_id=$sessionId')
    ]) {
      h.browser.returnEvents.add(PaymentBrowserReturn(uri));
    }
    await Future<void>.delayed(Duration.zero);
    expect(h.repository.confirmations, 0);
    expect(h.repository.cancellations, 0);
    expect(h.orders.reads, 0);
    expect(h.cart.itemCount.value, 2);
    expect(h.payment.phase.value, PaymentPhase.awaiting);
  });

  test('a rejected system-session return preserves a resumable payment',
      () async {
    await beginNative(h);
    await emitAndWait(h, callback(nonce: paymentId), PaymentPhase.error,
        browserClosed: true);
    expect(h.payment.hasPending, isTrue);
    expect(h.stores['guest']!.value, isNotNull);
    expect(h.repository.confirmations, 0);
    expect(h.cart.itemCount.value, 2);
  });

  test(
      'confirmation network failure is recoverable without another order or payment',
      () async {
    await beginNative(h);
    h.repository.confirming =
        () async => throw const ApiException(ApiFailureKind.network);
    await emitAndWait(h, callback(), PaymentPhase.error);
    expect(h.cart.itemCount.value, 2);
    h.repository.confirming = () async {
      h.orders.latest = orderWith(OrderPaymentStatus.paid);
      return const PaymentConfirmation(orderNo: 'P12345678', paid: true);
    };
    await h.payment.check();
    expect(h.payment.phase.value, PaymentPhase.paid);
    expect(h.orders.requests, isEmpty);
    expect(h.browser.opens, 0);
  });

  test('an unexpected confirmed order cannot clear the current bag', () async {
    await beginNative(h);
    h.repository.confirming = () async =>
        const PaymentConfirmation(orderNo: 'POTHER0001', paid: true);
    await emitAndWait(h, callback(), PaymentPhase.error);
    expect(h.orders.reads, 0);
    expect(h.cart.itemCount.value, 2);
  });

  test(
      'cold startup consumes a return only after the encrypted payment is restored',
      () async {
    await beginNative(h);
    h.payment.onClose();
    h.browser.initialReturn = PaymentBrowserReturn(callback());
    h.repository.confirming = () async {
      h.orders.latest = orderWith(OrderPaymentStatus.paid);
      return const PaymentConfirmation(orderNo: 'P12345678', paid: true);
    };
    h.payment = h.newService();
    final done = Completer<void>();
    final worker = ever(h.payment.phase, (value) {
      if (value == PaymentPhase.paid && !done.isCompleted) done.complete();
    });
    try {
      h.payment.onInit();
      await done.future.timeout(const Duration(seconds: 2));
      expect(h.repository.confirmations, 1);
      expect(h.cart.isEmpty, isTrue);
      expect(h.browser.opens, 0);
    } finally {
      worker.dispose();
    }
  });

  test('verified Android HTTPS return uses the same server confirmation flow',
      () async {
    await beginNative(h);
    h.repository.confirming = () async {
      h.orders.latest = orderWith(OrderPaymentStatus.paid);
      return const PaymentConfirmation(orderNo: 'P12345678', paid: true);
    };
    await emitAndWait(
        h,
        Uri.parse(
            'https://test.printine.dev/api/store/checkout/app-return?result=success&order=P12345678&state=$state&session_id=$sessionId'),
        PaymentPhase.paid);
    expect(h.repository.confirmations, 1);
  });

  test(
      'an account change while closing the browser cannot cancel the new payment',
      () async {
    await beginNative(h);
    final closing = Completer<void>(), release = Completer<void>();
    h.browser.closing = () {
      if (!closing.isCompleted) closing.complete();
      return release.future;
    };
    h.browser.returnEvents
        .add(PaymentBrowserReturn(callback(result: 'cancel', session: null)));
    await closing.future;
    h.session.customer.value = h.account.customer;
    await h.payment.ensureReady();
    await h.payment.begin(
        OrderCreated(
            order: h.orders.latest,
            accessToken: 'gst_fixture',
            checkoutUrl: checkoutUrl,
            checkoutSessionId: sessionId,
            checkoutReturnState: state),
        [line],
        h.payment.currentOwner);
    final id = h.payment.active.value!.id;
    release.complete();
    await Future<void>.delayed(Duration.zero);
    expect(h.repository.cancellations, 0);
    expect(h.repository.confirmations, 0);
    expect(h.payment.active.value!.id, id);
    expect(h.payment.active.value!.owner, startsWith('customer:'));
    h.browser.closing = null;
  });

  test('duplicate return notifications settle a paid bag once', () async {
    await beginNative(h);
    final waiting = Completer<PaymentConfirmation>();
    final started = Completer<void>();
    h.repository.confirming = () {
      if (!started.isCompleted) started.complete();
      return waiting.future;
    };
    h.browser.returnEvents.add(PaymentBrowserReturn(callback()));
    await started.future;
    h.browser.returnEvents.add(PaymentBrowserReturn(callback()));
    h.orders.latest = orderWith(OrderPaymentStatus.paid);
    waiting
        .complete(const PaymentConfirmation(orderNo: 'P12345678', paid: true));
    await h.payment.check();
    expect(h.repository.confirmations, 1);
    expect(h.cart.itemCount.value, 0);
  });

  test('return parser rejects duplicated, malformed, or unrelated links', () {
    expect(PaymentReturn.tryParse(callback())!.sessionId, sessionId);
    for (final text in [
      callback().toString() + '&state=' + state,
      callback().toString() + '#fragment',
      callback().toString().replaceFirst('checkout', 'evil'),
      callback().toString().replaceFirst(sessionId, 'cs_live_session0001'),
      callback().toString() + '&result=cancel',
      'https:missing-host'
    ]) {
      expect(
          PaymentReturn.tryParse(Uri.parse(text),
              apiOrigin: Uri.parse('https://test.printine.dev')),
          isNull);
    }
  });

  test('encrypted handoff keeps session binding and reads legacy records', () {
    final payment = PendingPayment(
        id: paymentId,
        owner: 'guest',
        orderNo: 'P12345678',
        accessToken: 'gst_fixture',
        url: checkoutUrl,
        sessionId: sessionId,
        returnState: state);
    final restored = PendingPayment.decode(payment.encode(), 'guest');
    expect(restored.sessionId, sessionId);
    expect(restored.returnState, state);
    final legacy = {
      ...jsonDecode(payment.encode()) as Map<String, dynamic>,
      'schemaVersion': 1
    }
      ..remove('sessionId')
      ..remove('returnState');
    expect(
        PendingPayment.decode(jsonEncode(legacy), 'guest').returnState, isNull);
  });

  test(
      'native system-session return delivers the callback without treating it as cancellation',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(NativePaymentBrowser.channel,
        (call) async {
      calls.add(call);
      return null;
    });
    final browser = NativePaymentBrowser();
    final events = <PaymentBrowserReturn>[];
    final subscription = browser.returns.listen(events.add);
    var closed = 0;
    try {
      await browser.open(checkoutUrl,
          appReturn: true, onClosed: () => closed++);
      final args = calls.single.arguments as Map;
      expect(args['appReturn'], isTrue);
      final data =
          const StandardMethodCodec().encodeMethodCall(MethodCall('returned', {
        'url': callback().toString(),
        'requestId': args['requestId'],
      }));
      await messenger.handlePlatformMessage(
          NativePaymentBrowser.channel.name, data, (_) {});
      expect(events.single.url, callback());
      expect(events.single.browserClosed, isTrue);
      expect(closed, 0);
      expect(await browser.isForeground(), isFalse);
    } finally {
      await subscription.cancel();
      await browser.close();
      NativePaymentBrowser.channel.setMethodCallHandler(null);
      messenger.setMockMethodCallHandler(NativePaymentBrowser.channel, null);
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
