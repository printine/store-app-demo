import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/core/config/app_config.dart';
import 'package:printine/app/core/network/api_client.dart';
import 'package:printine/app/core/network/session_transport.dart';
import 'package:printine/app/core/services/session_service.dart';
import 'package:printine/app/core/storage/secure_session_store.dart';
import 'package:printine/app/data/models/customer.dart';
import 'package:printine/app/modules/orders/widgets/order_item_image.dart';
import 'package:printine/app/shared/widgets/foundation/app_image.dart';

import '../support/fake_repositories.dart';

class _Store implements SecureSessionStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String _) async {}
  @override
  Future<void> delete() async {}
}

class _Images implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream,
      Future<void>? cancel) async {
    requests.add(options);
    return ResponseBody.fromBytes(
        base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVQIHWP4z8DwHwAFgAI/ScL/nwAAAABJRU5ErkJggg=='),
        200,
        headers: {
          Headers.contentTypeHeader: ['image/png']
        });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  tearDown(Get.reset);

  testWidgets('private preview uses authentication and is evicted on sign out',
      (tester) async {
    final transport = SessionTransport(tokenStore: _Store());
    final access = 'pat_${List.filled(43, 'a').join()}';
    await transport.tokens!.install({
      'tokenType': 'Bearer',
      'accessToken': access,
      'expiresIn': 900,
      'refreshToken': 'prt_${List.filled(43, 'r').join()}',
      'refreshExpiresIn': 2592000,
    }, await transport.tokens!.beginAuthentication());
    final adapter = _Images();
    final api = ApiClient(
        config: AppConfig(apiOrigin: Uri.parse('https://test.printine.dev')),
        sessionTransport: transport,
        dio: Dio()..httpClientAdapter = adapter);
    final session = SessionService(FakeAccountRepository(), transport);
    session.customer.value = const Customer(
        id: 'test',
        firstName: 'Alex',
        lastName: 'M',
        email: 'test@example.com',
        phone: '',
        location: '');
    Get.put<ApiClient>(api);
    Get.put<SessionService>(session);
    await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => const MaterialApp(
            home: Scaffold(
                body: SizedBox(
                    width: 76,
                    height: 76,
                    child: OrderItemImage(
                        title: 'Purchased design',
                        orderNo: 'P123456',
                        previewUrl: '/api/store/orders/P123456/items/0/preview',
                        imageUrl: null))))));
    await tester.pumpAndSettle();
    final images = find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is MemoryImage);
    expect(images, findsOneWidget);
    final provider = tester.widget<Image>(images).image;
    expect(adapter.requests.single.headers['Authorization'], 'Bearer $access');
    expect(adapter.requests.single.uri.path,
        '/api/store/orders/P123456/items/0/preview');
    await session.clearSession();
    await tester.pumpAndSettle();
    expect(images, findsNothing);
    expect(find.byType(AppImage), findsOneWidget);
    expect(PaintingBinding.instance.imageCache.containsKey(provider), isFalse);
    expect(adapter.requests, hasLength(1));
    expect(tester.takeException(), isNull);
  });
}
