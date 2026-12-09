import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:photo_view/photo_view.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/data/models/address.dart';
import 'package:printine/app/data/models/store_order.dart';
import 'package:printine/app/modules/orders/order_image_preview.dart';
import 'package:printine/app/modules/orders/widgets/order_item_image.dart';
import 'package:printine/app/routes/app_routes.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fake_repositories.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

/// A 1x1 transparent PNG, so network images resolve in tests instead of
/// failing with the default "400 for every request" test override.
final _transparentPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
  'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _ImageHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _FakeHttpClient(_transparentPng);
}

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this.bytes);
  final List<int> bytes;

  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeRequest(bytes);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeRequest(bytes);

  // Anything else Flutter touches on the client is irrelevant here.
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.bytes);
  final List<int> bytes;

  @override
  Future<HttpClientResponse> close() async => _FakeResponse(bytes);

  @override
  HttpHeaders get headers => _FakeHeaders();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse(this.bytes);
  final List<int> bytes;

  @override
  int get statusCode => HttpStatus.ok;

  @override
  int get contentLength => bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      Stream<List<int>>.fromIterable([bytes]).listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

const _address = Address(
  id: 'adr_1',
  firstName: 'Alex',
  lastName: 'Morgan',
  phone: '+1 202 555 0142',
  country: 'US',
  address1: '42 Canvas Lane',
  address2: '',
  city: 'Portland',
  state: 'OR',
  postal: '97205',
  isDefault: true);

StoreOrder _order() => const StoreOrder(
      orderNo: 'P100284',
      email: 'alex@example.com',
      date: 'Oct 23, 2026',
      status: 'In production',
      shippingMethod: 'Standard delivery',
      items: [
        OrderItem(
            title: 'Everyday Canvas Tote',
            variant: 'Natural',
            quantity: 1,
            unitPriceMinor: 2600,
            previewLabel: 'Make it yours.',
            imageUrl: 'https://cdn.test/tote.png'),
      ],
      subtotalMinor: 2600,
      shippingMinor: 600,
      totalMinor: 3200,
      address: _address,
      fulfillments: [],
      timeline: [],
    );

/// Order item thumbnails open a zoomable full-screen preview.
void main() {
  setUpAll(() => HttpOverrides.global = _ImageHttpOverrides());
  tearDownAll(() => HttpOverrides.global = null);
  tearDown(Get.reset);

  Future<void> openOrders(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final deps = await createTestDependencies(
      repository: FakeCatalogRepository(
          categories: testCategories, products: testProducts),
      accountRepository: FakeAccountRepository(authenticated: true),
      orderRepository: FakeOrderRepository(orders: [_order()]),
    );
    await tester.pumpWidget(PrintineApp(dependencies: deps));
    await tester.pump();
    Get.toNamed(AppRoutes.orders);
    // The order thumbnail shows a spinner until its image resolves, so settle
    // is unavailable; a bounded number of pumps is enough to lay the list out.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('tapping an order thumbnail opens the zoomable preview',
      (tester) async {
    await openOrders(tester);

    final thumb = find.byType(OrderItemImage);
    expect(thumb, findsOneWidget);

    await tester.tap(thumb);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(OrderImagePreviewPage), findsOneWidget);
    expect(find.byType(PhotoView), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('order-image-preview-close')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(OrderImagePreviewPage), findsNothing);
  });

  testWidgets('tapping a thumbnail in order detail opens the preview',
      (tester) async {
    await openOrders(tester);
    await tester.tap(find.text('#P100284'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final thumb = find.byType(OrderItemImage);
    expect(thumb, findsWidgets);

    await tester.tap(thumb.first);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(OrderImagePreviewPage), findsOneWidget);
    expect(find.byType(PhotoView), findsOneWidget);
  });
}
