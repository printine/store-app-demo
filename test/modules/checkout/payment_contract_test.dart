import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/config/app_config.dart';
import 'package:printine/app/core/network/api_client.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/services/payment_browser.dart';
import 'package:printine/app/data/models/store_order.dart';
import 'package:printine/app/data/repositories/checkout_payment_repository.dart';

import '../../data/repositories/http_order_repository_test.dart' show orderJson;
import '../../core/network/token_session_test.dart' show Adapter, response;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('checkout response validates payment status and browser URL', () {
    Map<String, Object?> payload(Object? status, Object? url) => {
          'order': {...orderJson(null), 'paymentStatus': status},
          'accessToken': 'gst_fixture',
          'checkoutUrl': url,
        };
    const valid = 'https://checkout.stripe.com/c/pay/cs_test_fixture#fixture';
    expect(
        OrderCreated.tryParse(payload('pending', valid))!
            .checkoutUrl
            .toString(),
        valid);
    for (final url in [
      null,
      '',
      'http://checkout.stripe.com/pay/test',
      'https://checkout.stripe.com.evil.example/pay/test',
      'https://secret@checkout.stripe.com/pay/test',
      'https://checkout.stripe.com:8443/pay/test',
      'javascript:alert(1)'
    ]) {
      expect(OrderCreated.tryParse(payload('pending', url)), isNull);
    }
    expect(OrderCreated.tryParse(payload('unexpected', valid)), isNull);
    expect(OrderCreated.tryParse(payload(null, null))!.order.paymentStatus,
        OrderPaymentStatus.notRequired);
    expect(
        StoreOrder.tryParse(
                {...orderJson(null), 'paymentStatus': 'unexpected'})!
            .paymentStatus,
        OrderPaymentStatus.unknown);
  });
  test(
      'public config and cancellation use the existing native mutation contract',
      () async {
    final adapter = Adapter((request) async {
      if (request.method == 'GET') return response({'stripe': true});
      expect(request.uri.path, '/api/store/checkout/stripe/cancel');
      expect(request.headers['x-printine-request'], '1');
      expect(
          request.data, {'orderNo': 'P12345678', 'accessToken': 'gst_fixture'});
      return response({'paymentStatus': 'paid'});
    });
    final api = ApiClient(
        config: AppConfig(apiOrigin: Uri.parse('https://test.printine.dev')),
        dio: Dio()..httpClientAdapter = adapter);
    final repo = HttpCheckoutPaymentRepository(api);
    expect(await repo.stripeEnabled(), isTrue);
    expect(adapter.requests.single.uri.path, '/api/store/checkout/config');
    expect(
        await repo.cancel('P12345678', 'gst_fixture'), OrderPaymentStatus.paid);
    adapter.handler = (_) async => response({'paymentStatus': 'unexpected'});
    await expectLater(
        repo.cancel('P12345678', 'gst_fixture'), throwsA(isA<ApiException>()));
    adapter.handler = (_) async => response({'stripe': 'true'});
    await expectLater(repo.stripeEnabled(), throwsA(isA<ApiException>()));
  });
  test('restart checkout flag is preserved without storing raw server text',
      () async {
    final exception = ApiException.fromDio(DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.badResponse,
        response: Response(
            requestOptions: RequestOptions(),
            statusCode: 409,
            data: {'restart': true, 'error': 'private server details'})));
    expect(exception.restartCheckout, isTrue);
    expect(exception.kind, ApiFailureKind.conflict);
    expect(exception.toString(), isNot(contains('private')));
  });

  test(
      'App confirmation posts the saved order credential and rejects mismatched results',
      () async {
    final adapter = Adapter((request) async {
      expect(request.uri.path, '/api/store/checkout/stripe/confirm');
      expect(request.method, 'POST');
      expect(request.headers['x-printine-request'], '1');
      expect(request.data, {
        'sessionId': 'cs_test_session0001',
        'orderNo': 'P12345678',
        'accessToken': 'gst_fixture'
      });
      expect(request.uri.query, isEmpty);
      return response({'orderNo': 'P12345678', 'paymentStatus': 'paid'});
    });
    final repo = HttpCheckoutPaymentRepository(ApiClient(
        config: AppConfig(apiOrigin: Uri.parse('https://test.printine.dev')),
        dio: Dio()..httpClientAdapter = adapter));
    expect(
        (await repo.confirm('cs_test_session0001', 'P12345678', 'gst_fixture'))
            .paid,
        isTrue);
    adapter.handler = (_) async =>
        response({'orderNo': 'POTHER0001', 'paymentStatus': 'paid'});
    await expectLater(
        repo.confirm('cs_test_session0001', 'P12345678', 'gst_fixture'),
        throwsA(isA<ApiException>()));
    adapter.handler = (_) async =>
        response({'orderNo': 'P12345678', 'paymentStatus': 'unexpected'});
    await expectLater(
        repo.confirm('cs_test_session0001', 'P12345678', 'gst_fixture'),
        throwsA(isA<ApiException>()));
  });
  test('iOS Safari callback is matched once and never receives app credentials',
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
    var closed = 0;
    try {
      final url =
          Uri.parse('https://checkout.stripe.com/c/pay/cs_test_fixture');
      await browser.open(url, onClosed: () => closed++);
      final args = calls.single.arguments as Map;
      expect(args.keys, unorderedEquals(['url', 'requestId']));
      expect(args['url'], url.toString());
      Future<void> send(String id) async {
        final data = const StandardMethodCodec()
            .encodeMethodCall(MethodCall('closed', {'requestId': id}));
        await messenger.handlePlatformMessage(
            NativePaymentBrowser.channel.name, data, (_) {});
      }

      await send('stale');
      expect(closed, 0);
      await send(args['requestId']);
      await send(args['requestId']);
      expect(closed, 1);
      await browser.open(url, onClosed: () => closed++);
      await browser.close();
      expect(calls.last.method, 'close');
      await send((calls[1].arguments as Map)['requestId']);
      expect(closed, 1);
      await expectLater(
          browser.open(Uri.parse('https://evil.example/pay'), onClosed: () {}),
          throwsA(isA<ApiException>()));
    } finally {
      await browser.close();
      NativePaymentBrowser.channel.setMethodCallHandler(null);
      messenger.setMockMethodCallHandler(NativePaymentBrowser.channel, null);
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test(
      'iOS visibility uses native foreground state only for the current browser',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    var visible = true;
    messenger.setMockMethodCallHandler(NativePaymentBrowser.channel,
        (call) async {
      calls.add(call);
      return call.method == 'isForeground' ? visible : null;
    });
    final browser = NativePaymentBrowser();
    try {
      expect(await browser.isForeground(), isFalse);
      expect(calls, isEmpty);
      await browser.open(
          Uri.parse('https://checkout.stripe.com/c/pay/cs_test_fixture'),
          onClosed: () {});
      final id = (calls.single.arguments as Map)['requestId'];
      expect(await browser.isForeground(), isTrue);
      expect(calls.last.arguments, {'requestId': id});
      visible = false;
      expect(await browser.isForeground(), isFalse);
      await browser.close();
      final count = calls.length;
      expect(await browser.isForeground(), isFalse);
      expect(calls, hasLength(count));
    } finally {
      await browser.close();
      NativePaymentBrowser.channel.setMethodCallHandler(null);
      messenger.setMockMethodCallHandler(NativePaymentBrowser.channel, null);
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
