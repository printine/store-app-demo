import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/core/config/api_endpoints.dart';
import 'package:printine/app/core/config/app_config.dart';
import 'package:printine/app/core/network/api_client.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/network/session_transport.dart';
import 'package:printine/app/core/network/token_session.dart';
import 'package:printine/app/core/services/session_service.dart';
import 'package:printine/app/core/services/turnstile_service.dart';
import 'package:printine/app/core/storage/secure_session_store.dart';
import 'package:printine/app/data/repositories/http_account_repository.dart';

class MemorySecureStore implements SecureSessionStore {
  String? value;
  bool failWrite = false;
  void expireAccess() {
    final record = jsonDecode(value!) as Map<String, dynamic>;
    record['accessExpiresAt'] = 0;
    value = jsonEncode(record);
  }

  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async {
    if (failWrite) throw StateError('secure store unavailable');
    this.value = value;
  }

  @override
  Future<void> delete() async => value = null;
}

class _DelayedReadStore extends MemorySecureStore {
  final started = Completer<void>();
  final result = Completer<String?>();
  @override
  Future<String?> read() {
    started.complete();
    return result.future;
  }
}

class Adapter implements HttpClientAdapter {
  Adapter(this.handler);
  Future<ResponseBody> Function(RequestOptions) handler;
  final requests = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(
      RequestOptions options, Stream<Uint8List>? stream, Future<void>? cancel) {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

String access(String char) => 'pat_${List.filled(43, char).join()}';
String refresh(String char) => 'prt_${List.filled(43, char).join()}';
Map<String, dynamic> pair(String char) => {
      'tokenType': 'Bearer',
      'accessToken': access(char),
      'expiresIn': 900,
      'refreshToken': refresh(char),
      'refreshExpiresIn': 2592000,
      'customer': {
        'id': 'customer1',
        'email': 'buyer@example.com',
        'firstName': 'Alex'
      },
    };
ResponseBody response(Object json,
        {int status = 200, Map<String, List<String>>? headers}) =>
    ResponseBody.fromString(jsonEncode(json), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      ...?headers,
    });

ApiClient client(MemorySecureStore store, Adapter adapter) => ApiClient(
      config: AppConfig(apiOrigin: Uri.parse('https://test.printine.dev')),
      sessionTransport: SessionTransport(tokenStore: store),
      dio: Dio()..httpClientAdapter = adapter,
    );

// These transport tests isolate token persistence from interactive verification.
// Turnstile configuration/challenge behavior is covered in turnstile_test.dart.
class DisabledVerification implements HumanVerification {
  const DisabledVerification();
  @override
  Future<String?> tokenFor(VerificationAction action) async => null;
}

HttpAccountRepository unprotectedAccountRepository(ApiClient api) =>
    HttpAccountRepository(api, verification: const DisabledVerification());

Future<void> signIn(ApiClient api) => unprotectedAccountRepository(api)
    .login(email: 'buyer@example.com', password: 'entered-password')
    .then((_) {});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(Get.reset);

  test(
      'a revoke waiting on storage cannot clear a newer authentication attempt',
      () async {
    final store = _DelayedReadStore();
    final adapter = Adapter((_) async => response({'ok': true}));
    final tokens = client(store, adapter).sessionTransport.tokens!;
    final revoking = tokens.revoke();
    await store.started.future;
    final signingIn = tokens.beginAuthentication();
    store.result.complete(null);
    final generation = await signingIn;
    await revoking;
    await tokens.install(pair('b'), generation);
    expect(store.value, contains(refresh('b')));
    expect(tokens.cachedCustomer, isNotNull);
    expect(adapter.requests, isEmpty);
  });

  test(
      'native login stores the token pair and account in the secure store, never password',
      () async {
    final store = MemorySecureStore();
    final adapter = Adapter((_) async => response(pair('a')));
    final api = client(store, adapter);
    await signIn(api);
    expect(adapter.requests.single.path, ApiEndpoints.authToken);
    expect(adapter.requests.single.headers['x-printine-request'], '1');
    expect(adapter.requests.single.followRedirects, isFalse);
    expect(jsonDecode(store.value!)['refreshToken'], refresh('a'));
    expect(store.value, isNot(contains('entered-password')));
    expect(jsonDecode(store.value!)['accessToken'], access('a'));
    expect(jsonDecode(store.value!)['customer']['email'], 'buyer@example.com');
    await api.getJson(ApiEndpoints.accountMe);
    expect(adapter.requests.last.headers['Authorization'],
        'Bearer ${access('a')}');
  });

  test('legacy refresh-only records restore and validate server identity',
      () async {
    final store = MemorySecureStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    final record = jsonDecode(store.value!) as Map<String, dynamic>;
    store.value = jsonEncode({
      'refreshToken': record['refreshToken'],
      'expiresAt': record['expiresAt'],
    });
    final adapter = Adapter((options) async {
      if (options.path == ApiEndpoints.authRefresh) {
        expect((options.data as Map)['refreshToken'], refresh('a'));
        expect(options.headers['Authorization'], isNull);
        expect(store.value, isNull); // Cannot replay after a process death.
        return response(pair('b'));
      }
      expect(options.headers['Authorization'], 'Bearer ${access('b')}');
      return response({'customer': pair('b')['customer']});
    });
    final api = client(store, adapter);
    final service =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    await service.restore();
    expect(service.customer.value?.firstName, 'Alex');
    expect(adapter.requests.map((r) => r.path),
        [ApiEndpoints.authRefresh, ApiEndpoints.accountMe]);
    expect(jsonDecode(store.value!)['refreshToken'], refresh('b'));
  });

  test('concurrent 401s share one refresh and retry each original request once',
      () async {
    final store = MemorySecureStore();
    final gate = Completer<void>();
    var staleRequests = 0;
    var rotations = 0;
    final adapter = Adapter((options) async {
      if (options.path == ApiEndpoints.authToken) return response(pair('a'));
      if (options.path == ApiEndpoints.authRefresh) {
        rotations++;
        await gate.future;
        return response(pair('b'));
      }
      if (options.headers['Authorization'] == 'Bearer ${access('a')}') {
        staleRequests++;
        if (staleRequests == 3) gate.complete();
        return response({'error': 'expired'}, status: 401);
      }
      expect(options.headers['Authorization'], 'Bearer ${access('b')}');
      return response({'ok': true});
    });
    final api = client(store, adapter);
    await signIn(api);
    await Future.wait(
        List.generate(3, (_) => api.getJson(ApiEndpoints.accountMe)));
    expect(rotations, 1);
    expect(staleRequests, 3);
    expect(adapter.requests.where((r) => r.path == ApiEndpoints.accountMe),
        hasLength(6));
  });

  test(
      'refresh rejection clears both secure credential and observable identity',
      () async {
    final store = MemorySecureStore();
    final adapter = Adapter((options) async =>
        options.path == ApiEndpoints.authToken
            ? response(pair('a'))
            : response({'error': 'revoked'}, status: 401));
    final api = client(store, adapter);
    final service =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    await service.login(
        email: 'buyer@example.com', password: 'entered-password');
    await expectLater(
        api.getJson(ApiEndpoints.accountMe), throwsA(isA<ApiException>()));
    expect(store.value, isNull);
    expect(service.isAuthenticated, isFalse);
    expect(adapter.requests.where((r) => r.path == ApiEndpoints.authRefresh),
        hasLength(1));
  });

  test('lost refresh response is not retried, even after restart', () async {
    final store = MemorySecureStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    store.expireAccess();
    final adapter = Adapter((options) async => throw DioException(
        requestOptions: options, type: DioExceptionType.receiveTimeout));
    await expectLater(client(store, adapter).getJson(ApiEndpoints.accountMe),
        throwsA(isA<ApiException>()));
    expect(store.value, isNull);
    final next = Adapter((_) async => response({}, status: 401));
    await expectLater(client(store, next).getJson(ApiEndpoints.accountMe),
        throwsA(isA<ApiException>()));
    expect(next.requests.single.path, ApiEndpoints.accountMe);
  });

  test('logout clears local credentials even when revoke is offline', () async {
    final store = MemorySecureStore();
    final adapter = Adapter((options) async {
      if (options.path == ApiEndpoints.authToken) return response(pair('a'));
      expect(options.path, ApiEndpoints.authRevoke);
      expect((options.data as Map)['refreshToken'], refresh('a'));
      expect(store.value, isNull);
      throw DioException(
          requestOptions: options, type: DioExceptionType.connectionError);
    });
    final api = client(store, adapter);
    final service =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    await service.login(
        email: 'buyer@example.com', password: 'entered-password');
    await service.logout();
    expect(service.isAuthenticated, isFalse);
    expect(store.value, isNull);
  });

  test('late refresh cannot resurrect a logged out session', () async {
    final store = MemorySecureStore();
    final token = TokenSession(store);
    await token.install(pair('a'), await token.beginAuthentication());
    final started = Completer<void>();
    final reply = Completer<Map<String, dynamic>>();
    token.request = (_, __) {
      started.complete();
      return reply.future;
    };
    final rotating = token.accessToken(rejectedToken: access('a'));
    final assertion = expectLater(rotating, throwsA(isA<ApiException>()));
    await started.future;
    await token.clear();
    reply.complete(pair('b'));
    await assertion;
    expect(store.value, isNull);
    expect(await token.accessToken(), isNull);
  });

  test('public requests and other origins neither restore nor leak bearer',
      () async {
    final store = MemorySecureStore();
    final adapter = Adapter((_) async => response(pair('a')));
    final api = client(store, adapter);
    await signIn(api);
    await api.getJson('https://other.example/api/store/account/me');
    expect(adapter.requests.last.headers['Authorization'], isNull);
    final restored = client(store, adapter);
    await restored.getJson(ApiEndpoints.catalog);
    expect(adapter.requests.last.headers['Authorization'], isNull);
    expect(adapter.requests.where((r) => r.path == ApiEndpoints.authRefresh),
        isEmpty);
  });

  test('registration exchanges credentials once and discards account cookie',
      () async {
    final store = MemorySecureStore();
    final adapter = Adapter((options) async {
      if (options.path == ApiEndpoints.accountRegister) {
        return response({
          'customer': pair('a')['customer']
        }, headers: {
          'set-cookie': [
            'printine_customer_session=browser-only; Path=/; HttpOnly'
          ],
        });
      }
      expect(options.headers['cookie'], isNull);
      return response(pair('a'));
    });
    final api = client(store, adapter);
    await unprotectedAccountRepository(api).register(
        firstName: 'Alex',
        lastName: 'M',
        email: 'buyer@example.com',
        password: 'entered-password');
    expect(adapter.requests.map((r) => r.path),
        [ApiEndpoints.accountRegister, ApiEndpoints.authToken]);
    expect(store.value, contains(refresh('a')));
    expect(
        await api.sessionTransport
            .cookiesFor(Uri.parse('https://test.printine.dev')),
        isEmpty);
  });

  test('secure write failure cannot publish a successful login', () async {
    final store = MemorySecureStore()..failWrite = true;
    final api = client(store, Adapter((_) async => response(pair('a'))));
    final service =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    await expectLater(
        service.login(email: 'buyer@example.com', password: 'entered-password'),
        throwsA(anything));
    expect(service.isAuthenticated, isFalse);
    expect(store.value, isNull);
  });

  test('registration reports account created if token exchange fails',
      () async {
    final store = MemorySecureStore();
    final adapter = Adapter((options) async =>
        options.path == ApiEndpoints.accountRegister
            ? response({'customer': pair('a')['customer']})
            : response({'error': 'unavailable'}, status: 503));
    await expectLater(
        unprotectedAccountRepository(client(store, adapter)).register(
            firstName: 'Alex',
            lastName: 'M',
            email: 'buyer@example.com',
            password: 'entered-password'),
        throwsA(isA<AccountCreatedSignInException>()));
    expect(
        adapter.requests.where((r) => r.path == ApiEndpoints.accountRegister),
        hasLength(1));
    expect(store.value, isNull);
  });

  test('mutation retry preserves its body and idempotency key', () async {
    final store = MemorySecureStore();
    final writes = <RequestOptions>[];
    final adapter = Adapter((options) async {
      if (options.path == ApiEndpoints.authToken) return response(pair('a'));
      if (options.path == ApiEndpoints.authRefresh) return response(pair('b'));
      writes.add(options);
      return response({'ok': true}, status: writes.length == 1 ? 401 : 200);
    });
    final api = client(store, adapter);
    await signIn(api);
    await api.postJson(ApiEndpoints.accountCart,
        data: {'operation': 'add', 'mutationId': 'cm_stable'});
    expect(writes, hasLength(2));
    expect(writes.every((r) => r.method == 'POST'), isTrue);
    expect(writes[0].data, writes[1].data);
  });

  test('late response from previous identity cannot retry as a new account',
      () async {
    final store = MemorySecureStore();
    final started = Completer<void>();
    final reply = Completer<ResponseBody>();
    var loginCount = 0;
    final adapter = Adapter((options) async {
      if (options.path == ApiEndpoints.authToken)
        return response(pair(++loginCount == 1 ? 'a' : 'b'));
      started.complete();
      return reply.future;
    });
    final api = client(store, adapter);
    await signIn(api);
    final oldRequest =
        api.postJson(ApiEndpoints.accountCart, data: {'mutationId': 'cm_old'});
    final assertion = expectLater(
        oldRequest,
        throwsA(isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiFailureKind.cancelled)));
    await started.future;
    await signIn(api);
    reply.complete(response({'error': 'expired'}, status: 401));
    await assertion;
    expect(adapter.requests.where((r) => r.path == ApiEndpoints.authRefresh),
        isEmpty);
    expect(adapter.requests.where((r) => r.path == ApiEndpoints.accountCart),
        hasLength(1));
    expect(store.value, contains(refresh('b')));
  });

  test('overlapping login attempts cannot commit an older generation',
      () async {
    final store = MemorySecureStore();
    final tokens = TokenSession(store);
    final first = tokens.beginAuthentication();
    final second = tokens.beginAuthentication();
    final oldGeneration = await first;
    final currentGeneration = await second;
    expect(oldGeneration, isNot(currentGeneration));
    await tokens.install(pair('b'), currentGeneration);
    await expectLater(
        tokens.install(pair('a'), oldGeneration), throwsA(isA<ApiException>()));
    expect(store.value, contains(refresh('b')));
  });

  test('password change clears persistent session', () async {
    final store = MemorySecureStore();
    final adapter = Adapter((options) async => response(
        options.path == ApiEndpoints.authToken ? pair('a') : {'ok': true}));
    final api = client(store, adapter);
    final service =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    await service.login(
        email: 'buyer@example.com', password: 'entered-password');
    await service.changePassword(
        currentPassword: 'entered-password', newPassword: 'new-password-123');
    expect(service.isAuthenticated, isFalse);
    expect(store.value, isNull);
  });

  test('expired or corrupt stored credentials are discarded without refreshing',
      () async {
    for (final record in [
      'invalid-json',
      jsonEncode({
        'refreshToken': refresh('a'),
        'expiresAt': 0,
      })
    ]) {
      final store = MemorySecureStore()..value = record;
      final adapter = Adapter((_) async => response({}, status: 401));
      await expectLater(client(store, adapter).getJson(ApiEndpoints.accountMe),
          throwsA(isA<ApiException>()));
      expect(store.value, isNull);
      expect(adapter.requests.single.path, ApiEndpoints.accountMe);
    }
  });

  test('a late startup restore cannot clear a newly signed in customer',
      () async {
    final store = MemorySecureStore();
    final started = Completer<void>();
    final reply = Completer<ResponseBody>();
    final adapter = Adapter((options) async {
      if (options.path == ApiEndpoints.authToken) return response(pair('a'));
      started.complete();
      return reply.future;
    });
    final api = client(store, adapter);
    // Startup now skips /me for a confirmed guest. Exercise the real race with
    // an older saved account being validated while a new login completes.
    final tokens = api.sessionTransport.tokens!;
    await tokens.install(pair('b'), await tokens.beginAuthentication());
    final service =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    final restoring = service.restore();
    await started.future;
    await service.login(
        email: 'buyer@example.com', password: 'entered-password');
    reply.complete(response({}, status: 401));
    await restoring;
    expect(service.isAuthenticated, isTrue);
    expect(store.value, contains(refresh('a')));
  });

  test('private order previews use bearer auth and return image bytes',
      () async {
    final store = MemorySecureStore();
    final adapter = Adapter((options) async {
      if (options.path == ApiEndpoints.authToken) return response(pair('a'));
      expect(options.headers['Authorization'], 'Bearer ${access('a')}');
      expect(options.followRedirects, isFalse);
      expect(options.responseType, ResponseType.bytes);
      return ResponseBody.fromBytes([137, 80, 78, 71], 200,
          headers: {
            Headers.contentTypeHeader: ['image/png']
          });
    });
    final api = client(store, adapter);
    await signIn(api);
    expect(
        await api.getOrderPreview('/api/store/orders/P123456/items/0/preview'),
        [137, 80, 78, 71]);
  });

  test('guest preview credentials stay on the configured order endpoint',
      () async {
    final store = MemorySecureStore();
    final adapter = Adapter((options) async {
      expect(options.headers['Authorization'], isNull);
      expect(options.queryParameters['access_token'], 'guest-test-credential');
      expect(options.followRedirects, isFalse);
      return ResponseBody.fromBytes([1, 2, 3], 200,
          headers: {
            Headers.contentTypeHeader: ['image/webp']
          });
    });
    final api = client(store, adapter);
    expect(
        await api.getOrderPreview('/api/store/orders/P123456/items/0/preview',
            guestAccessToken: 'guest-test-credential'),
        [1, 2, 3]);
    expect(adapter.requests, hasLength(1));
  });

  test(
      'private previews reject foreign origins, redirects and unexpected paths',
      () async {
    final adapter = Adapter((_) async => response({}));
    final api = client(MemorySecureStore(), adapter);
    for (final path in [
      'https://other.example/api/store/orders/P123456/items/0/preview',
      'http://test.printine.dev/api/store/orders/P123456/items/0/preview',
      'javascript:alert(1)',
      '/api/store/account/me',
      '/api/store/orders/P123456/items/50/preview',
      '/api/store/orders/P123456/items/0/preview?access_token=unexpected',
      '/api/store/orders/P123456/items/0/preview#fragment',
    ]) {
      await expectLater(
          api.getOrderPreview(path, guestAccessToken: 'guest-test-credential'),
          throwsA(isA<ApiException>()
              .having((e) => e.kind, 'kind', ApiFailureKind.invalidResponse)));
    }
    expect(adapter.requests, isEmpty);
  });

  test('a preview 401 refreshes once through the same session', () async {
    final store = MemorySecureStore();
    final adapter = Adapter((options) async {
      if (options.path == ApiEndpoints.authToken) return response(pair('a'));
      if (options.path == ApiEndpoints.authRefresh) return response(pair('b'));
      if (options.headers['Authorization'] == 'Bearer ${access('a')}') {
        return response({'error': 'expired'}, status: 401);
      }
      expect(options.headers['Authorization'], 'Bearer ${access('b')}');
      return ResponseBody.fromBytes([1, 2, 3], 200,
          headers: {
            Headers.contentTypeHeader: ['image/webp']
          });
    });
    final api = client(store, adapter);
    await signIn(api);
    expect(
        await api.getOrderPreview('/api/store/orders/P123456/items/0/preview'),
        [1, 2, 3]);
    expect(adapter.requests.where((r) => r.path == ApiEndpoints.authRefresh),
        hasLength(1));
    expect(store.value, contains(refresh('b')));
  });

  test('non-image and redirected preview responses are rejected', () async {
    for (final code in [200, 302]) {
      final adapter = Adapter(
          (_) async => ResponseBody.fromString('not an image', code, headers: {
                Headers.contentTypeHeader: ['text/html'],
                'location': ['https://other.example']
              }));
      await expectLater(
          client(MemorySecureStore(), adapter)
              .getOrderPreview('/api/store/orders/P123456/items/0/preview'),
          throwsA(isA<ApiException>()));
      expect(adapter.requests, hasLength(1));
    }
  });

  test('platform store passes scoped records through the native channel',
      () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PlatformSessionStore.channel, (call) async {
      calls.add(call);
      return call.method == 'read' ? 'test-record' : null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(PlatformSessionStore.channel, null));
    final store = PlatformSessionStore('dev|store|https://example.com');
    expect(await store.read(), 'test-record');
    await store.write('test-record');
    await store.delete();
    expect(calls.map((c) => c.method), ['read', 'write', 'delete']);
    expect(calls.every((c) => (c.arguments as Map)['scope'] == store.scope),
        isTrue);
  });
}
