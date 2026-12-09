import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/core/config/api_endpoints.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/services/session_service.dart';

import 'token_session_test.dart'
    show
        unprotectedAccountRepository,
        MemorySecureStore,
        Adapter,
        client,
        signIn,
        pair,
        response,
        access,
        refresh;

class FlakyReadStore extends MemorySecureStore {
  bool failRead = true;
  @override
  Future<String?> read() async {
    if (failRead) throw PlatformException(code: 'secure_store_unavailable');
    return super.read();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(Get.reset);

  test('an offline cold start retains the durable account session', () async {
    final store = MemorySecureStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    final saved = store.value;
    final api = client(store, Adapter((options) async {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'No connection',
        error: const SocketException('No connection'),
      );
    }));
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);

    await session.restore();

    expect(store.value, saved,
        reason: 'Opening the app without a connection must not erase login');
    expect(session.isAuthenticated, isTrue);
    expect(session.lastError.value?.kind, ApiFailureKind.network);
  });

  test('local initialization restores before UI without contacting the server',
      () async {
    final store = MemorySecureStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    final adapter = Adapter((options) async {
      expect(options.path, ApiEndpoints.accountMe);
      expect(options.headers['Authorization'], 'Bearer ${access('a')}');
      return response({'customer': pair('a')['customer']});
    });
    final api = client(store, adapter);

    await api.sessionTransport.tokens!.initialize();
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    expect(session.customer.value?.firstName, 'Alex');
    expect(adapter.requests, isEmpty);
    expect(session.isRestoring.value, isTrue);

    await session.restore();
    expect(session.isRestoring.value, isFalse);
    expect(adapter.requests.map((r) => r.path), [ApiEndpoints.accountMe]);
  });

  test(
      'a receive timeout validating a saved access token keeps login on restart',
      () async {
    final store = MemorySecureStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    final saved = store.value;
    for (var restart = 0; restart < 2; restart++) {
      final api = client(store, Adapter((options) async {
        expect(options.path, ApiEndpoints.accountMe);
        throw DioException(
            requestOptions: options, type: DioExceptionType.receiveTimeout);
      }));
      await api.sessionTransport.tokens!.initialize();
      final session = SessionService(
          unprotectedAccountRepository(api), api.sessionTransport);
      await session.restore();
      expect(session.isAuthenticated, isTrue);
      expect(session.lastError.value?.kind, ApiFailureKind.timeout);
      expect(store.value, saved);
    }
  });

  test('a refresh connection failure preserves the single-use token for retry',
      () async {
    final store = MemorySecureStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    store.expireAccess();
    final saved = store.value;
    var offline = true;
    final adapter = Adapter((options) async {
      if (options.path == ApiEndpoints.authRefresh) {
        expect((options.data as Map)['refreshToken'], refresh('a'));
        if (offline) {
          throw DioException.connectionError(
              requestOptions: options,
              reason: 'DNS unavailable',
              error: const SocketException('DNS unavailable'));
        }
        return response(pair('b'));
      }
      expect(options.headers['Authorization'], 'Bearer ${access('b')}');
      return response({'customer': pair('b')['customer']});
    });
    final api = client(store, adapter);
    await api.sessionTransport.tokens!.initialize();
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    await session.restore();
    expect(session.isAuthenticated, isTrue);
    expect(store.value, saved);

    offline = false;
    await session.restore();
    expect(session.isAuthenticated, isTrue);
    expect(session.lastError.value, isNull);
    expect(store.value, contains(refresh('b')));
  });

  test(
      'connection establishment timeout can retry after another process starts',
      () async {
    final store = MemorySecureStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    store.expireAccess();
    final saved = store.value;
    final offline = client(store, Adapter((options) async {
      throw DioException.connectionTimeout(
          requestOptions: options, timeout: const Duration(seconds: 10));
    }));
    await expectLater(
        offline.getJson(ApiEndpoints.accountMe), throwsA(isA<ApiException>()));
    expect(store.value, saved);
    final online = client(
        store,
        Adapter((options) async => options.path == ApiEndpoints.authRefresh
            ? response(pair('b'))
            : response({'customer': pair('b')['customer']})));
    final session = SessionService(
        unprotectedAccountRepository(online), online.sessionTransport);
    await session.restore();
    expect(session.isAuthenticated, isTrue);
    expect(store.value, contains(refresh('b')));
  });

  test('a closed response connection must not be treated as an unsent refresh',
      () async {
    final store = MemorySecureStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    store.expireAccess();
    final api = client(store, Adapter((options) async {
      throw DioException.connectionError(
          requestOptions: options,
          reason: 'Response closed',
          error: const HttpException('Response closed'));
    }));
    await api.sessionTransport.tokens!.initialize();
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    await session.restore();
    expect(store.value, isNull);
    expect(session.isAuthenticated, isFalse);
  });

  test('a temporary secure-store read failure does not delete the saved record',
      () async {
    final store = FlakyReadStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    final saved = store.value;
    final api = client(store,
        Adapter((_) async => response({'customer': pair('a')['customer']})));
    await expectLater(api.sessionTransport.tokens!.initialize(),
        throwsA(isA<PlatformException>()));
    expect(store.value, saved);
    store.failRead = false;
    await api.sessionTransport.tokens!.initialize();
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    expect(session.isAuthenticated, isTrue);
    await session.restore();
    expect(session.isAuthenticated, isTrue);
  });

  test('concurrent restores share validation and logout beats its late result',
      () async {
    final store = MemorySecureStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    final started = Completer<void>();
    final reply = Completer<ResponseBody>();
    final adapter = Adapter((options) async {
      if (options.path == ApiEndpoints.authRevoke) return response({});
      started.complete();
      return reply.future;
    });
    final api = client(store, adapter);
    await api.sessionTransport.tokens!.initialize();
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    final first = session.restore();
    final second = session.restore();
    await started.future;
    expect(adapter.requests, hasLength(1));
    expect(session.isAuthenticated, isTrue);
    await session.logout();
    reply.complete(response({'customer': pair('a')['customer']}));
    await Future.wait([first, second]);
    expect(session.isAuthenticated, isFalse);
    expect(store.value, isNull);
  });

  test('foreground retries a temporary validation failure without signing in',
      () async {
    final store = MemorySecureStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    var offline = true;
    final api = client(store, Adapter((options) async {
      if (offline)
        throw DioException(
            requestOptions: options, type: DioExceptionType.receiveTimeout);
      return response({'customer': pair('a')['customer']});
    }));
    await api.sessionTransport.tokens!.initialize();
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    await session.restore();
    offline = false;
    session.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await session.restore();
    expect(session.isAuthenticated, isTrue);
    expect(session.lastError.value, isNull);
  });

  test('an expired saved session cannot publish a cached customer', () async {
    final store = MemorySecureStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    store.value = jsonEncode(
        {...jsonDecode(store.value!) as Map<String, dynamic>, 'expiresAt': 0});
    final api = client(store, Adapter((_) async => response({}, status: 401)));
    await api.sessionTransport.tokens!.initialize();
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    expect(session.isAuthenticated, isFalse);
    expect(store.value, isNull);
    await session.restore();
    expect(session.isRestoring.value, isFalse);
  });

  test('server profile updates replace the encrypted snapshot for next launch',
      () async {
    final store = MemorySecureStore();
    await signIn(client(store, Adapter((_) async => response(pair('a')))));
    final updated = {
      ...pair('a')['customer'] as Map<String, dynamic>,
      'firstName': 'Updated'
    };
    final api =
        client(store, Adapter((_) async => response({'customer': updated})));
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    await session.restore();
    final next = client(
        store, Adapter((_) async => throw StateError('No network before UI')));
    await next.sessionTransport.tokens!.initialize();
    final restored = SessionService(
        unprotectedAccountRepository(next), next.sessionTransport);
    expect(restored.customer.value?.firstName, 'Updated');
  });
}
