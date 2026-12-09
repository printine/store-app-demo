import 'dart:async';
import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/config/app_config.dart';
import 'package:printine/app/core/network/api_client.dart';
import 'package:printine/app/core/network/guest_cookie_jar.dart';
import 'package:printine/app/core/network/session_transport.dart';
import 'package:printine/app/core/storage/secure_session_store.dart';

import 'token_session_test.dart' show Adapter, MemorySecureStore, response;

final guestOrigin = Uri.parse('https://test.printine.dev');
String guestToken(String char) => List.filled(43, char).join();
Cookie guestCookie(String char, {int maxAge = 2592000}) =>
    Cookie(GuestCookieJar.cookieName, guestToken(char))
      ..path = '/'
      ..secure = true
      ..httpOnly = true
      ..maxAge = maxAge;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('restart restores only guest identity with the original absolute expiry',
      () async {
    final store = MemorySecureStore();
    var now = DateTime.now().toUtc();
    final first =
        GuestCookieJar(origin: guestOrigin, store: store, now: () => now);
    await first.saveFromResponse(
        guestOrigin, [guestCookie('a'), Cookie('other', 'memory-only')]);
    final identity = await first.identity();
    final saved = jsonDecode(store.value!);
    expect(store.value, isNot(contains('memory-only')));
    now = now.add(const Duration(days: 12));
    final second =
        GuestCookieJar(origin: guestOrigin, store: store, now: () => now);
    final restored = await second
        .loadForRequest(guestOrigin.resolve('/api/store/customizations'));
    expect(restored.single.value, guestToken('a'));
    expect(restored.single.secure && restored.single.httpOnly, isTrue);
    expect(restored.single.expires!.millisecondsSinceEpoch, saved['expiresAt']);
    expect(await second.identity(), identity);
    expect(jsonDecode(store.value!)['expiresAt'], saved['expiresAt']);
    now = now.add(const Duration(days: 19));
    expect(await second.loadForRequest(guestOrigin), isEmpty);
    expect(await second.identity(), isNull);
    expect(store.value, isNull);
  });

  test(
      'foreign host, subdomain, port and HTTP never receive or replace the cookie',
      () async {
    final store = MemorySecureStore();
    final jar = GuestCookieJar(origin: guestOrigin, store: store);
    await jar.saveFromResponse(guestOrigin, [guestCookie('a')]);
    final saved = store.value;
    for (final uri in [
      Uri.parse('https://other.test'),
      Uri.parse('https://sub.test.printine.dev'),
      Uri.parse('https://test.printine.dev:444'),
      Uri.parse('http://test.printine.dev')
    ]) {
      expect(await jar.loadForRequest(uri), isEmpty);
      await jar.saveFromResponse(uri, [guestCookie('b')]);
      expect(store.value, saved);
    }
    expect(
        (await jar.loadForRequest(guestOrigin)).single.value, guestToken('a'));
  });

  test(
      'server deletion is durable and session cookies do not become persistent',
      () async {
    final store = MemorySecureStore();
    final jar = GuestCookieJar(origin: guestOrigin, store: store);
    await jar.saveFromResponse(guestOrigin, [guestCookie('a')]);
    await jar.saveFromResponse(guestOrigin, [guestCookie('a', maxAge: 0)]);
    expect(await jar.loadForRequest(guestOrigin), isEmpty);
    expect(store.value, isNull);
    await jar.saveFromResponse(guestOrigin,
        [Cookie(GuestCookieJar.cookieName, guestToken('b'))..path = '/']);
    expect(
        (await jar.loadForRequest(guestOrigin)).single.value, guestToken('b'));
    expect(store.value, isNull);
    expect(
        await GuestCookieJar(origin: guestOrigin, store: store)
            .loadForRequest(guestOrigin),
        isEmpty);
  });

  test('invalid, expired and wrong-origin records are discarded', () async {
    final store = MemorySecureStore();
    final jar = GuestCookieJar(origin: guestOrigin, store: store);
    await jar.saveFromResponse(guestOrigin, [guestCookie('a')]);
    final valid = jsonDecode(store.value!);
    for (final raw in [
      'broken',
      jsonEncode({...valid, 'origin': 'https://other.test'}),
      jsonEncode({...valid, 'value': 'invalid'}),
      jsonEncode({...valid, 'expiresAt': 0}),
      jsonEncode({...valid, 'schemaVersion': 99})
    ]) {
      store.value = raw;
      expect(
          await GuestCookieJar(origin: guestOrigin, store: store)
              .loadForRequest(guestOrigin),
          isEmpty);
      expect(store.value, isNull);
    }
  });

  test(
      'cookie rotation changes the local identity while repeated issuance preserves it',
      () async {
    final store = MemorySecureStore();
    final jar = GuestCookieJar(origin: guestOrigin, store: store);
    await jar.saveFromResponse(guestOrigin, [guestCookie('a')]);
    final identity = await jar.identity();
    await jar.saveFromResponse(guestOrigin, [guestCookie('a')]);
    expect(await jar.identity(), identity);
    await jar.saveFromResponse(guestOrigin, [guestCookie('b')]);
    expect(await jar.identity(), isNot(identity));
  });

  test('secure write failures cannot acknowledge a newly issued guest identity',
      () async {
    final store = MemorySecureStore()..failWrite = true;
    final jar = GuestCookieJar(origin: guestOrigin, store: store);
    await expectLater(jar.saveFromResponse(guestOrigin, [guestCookie('a')]),
        throwsStateError);
    expect(store.value, isNull);
    expect(await jar.identity(), isNull);
    expect(await jar.loadForRequest(guestOrigin), isEmpty);
  });

  test(
      'queued clear waits for an in-flight credential write and leaves no restored copy',
      () async {
    final store = GatedGuestStore();
    final jar = GuestCookieJar(origin: guestOrigin, store: store);
    final saving = jar.saveFromResponse(guestOrigin, [guestCookie('a')]);
    await store.entered.future;
    final clearing = jar.deleteAll();
    store.gate.complete();
    await saving;
    await clearing;
    expect(store.value, isNull);
    expect(await GuestCookieJar(origin: guestOrigin, store: store).identity(),
        isNull);
  });

  test(
      'Dio persists and restores the guest cookie before replaying private requests',
      () async {
    final store = MemorySecureStore();
    ApiClient client(Adapter adapter) => ApiClient(
        config: AppConfig(apiOrigin: guestOrigin),
        sessionTransport: SessionTransport(
            tokenStore: MemorySecureStore(),
            cookieJar: GuestCookieJar(origin: guestOrigin, store: store)),
        dio: Dio()..httpClientAdapter = adapter);
    final first = client(Adapter((_) async => response({
          'ok': true
        }, headers: {
          'set-cookie': [
            '${GuestCookieJar.cookieName}=${guestToken('a')}; Path=/; Max-Age=2592000; HttpOnly; Secure',
            'printine_customer_session=must-not-persist; Path=/; HttpOnly'
          ]
        })));
    await first.postJson('/api/store/customizations', data: {});
    expect(store.value, contains(guestToken('a')));
    final adapter = Adapter((options) async {
      expect(options.headers['cookie'],
          '${GuestCookieJar.cookieName}=${guestToken('a')}');
      expect(options.headers['Authorization'], isNull);
      return response({'ok': true});
    });
    await client(adapter).getJson('/api/v1/editor/shapes');
    expect(adapter.requests, hasLength(1));
  });

  test('native error responses still discard browser account cookies',
      () async {
    final store = MemorySecureStore();
    final transport = SessionTransport(
        tokenStore: MemorySecureStore(),
        cookieJar: GuestCookieJar(origin: guestOrigin, store: store));
    final api = ApiClient(
        config: AppConfig(apiOrigin: guestOrigin),
        sessionTransport: transport,
        dio: Dio()
          ..httpClientAdapter = Adapter((_) async => response({},
              status: 400,
              headers: {
                'set-cookie': [
                  'printine_customer_session=browser-only; Path=/; HttpOnly'
                ]
              })));
    await expectLater(api.getJson('/api/store/account/me'), throwsA(anything));
    expect(await transport.cookiesFor(guestOrigin), isEmpty);
    expect(store.value, isNull);
  });

  test(
      'account logout clears transient cookies while preserving a separate guest identity',
      () async {
    final store = MemorySecureStore();
    final jar = GuestCookieJar(origin: guestOrigin, store: store);
    await jar.saveFromResponse(
        guestOrigin, [guestCookie('a'), Cookie('other', 'temporary')]);
    final identity = await jar.identity();
    final transport =
        SessionTransport(tokenStore: MemorySecureStore(), cookieJar: jar);
    await transport.clear(preserveGuest: true);
    expect(
        (await jar.loadForRequest(guestOrigin)).single.value, guestToken('a'));
    expect(await GuestCookieJar(origin: guestOrigin, store: store).identity(),
        identity);
    await transport.clear();
    expect(store.value, isNull);
  });
}

class GatedGuestStore implements SecureSessionStore {
  String? value;
  final entered = Completer<void>(), gate = Completer<void>();
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async {
    entered.complete();
    await gate.future;
    this.value = value;
  }

  @override
  Future<void> delete() async {
    value = null;
  }
}
