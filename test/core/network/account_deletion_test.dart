import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/core/config/api_endpoints.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/services/order_access_service.dart';
import 'package:printine/app/core/services/session_service.dart';

import 'token_session_test.dart'
    show
        Adapter,
        MemorySecureStore,
        client,
        pair,
        response,
        signIn,
        unprotectedAccountRepository;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(Get.reset);

  test(
      'deletion uses authenticated POST and clears durable identity and order access only after confirmed deletion',
      () async {
    final store = MemorySecureStore();
    final adapter = Adapter((_) async => response(pair('a')));
    final api = client(store, adapter);
    await signIn(api);
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    final access = Get.put(OrderAccessService())
      ..remember('P12345678', 'secret');
    final reply = Completer<void>();
    adapter.handler = (request) async {
      expect(request.path, ApiEndpoints.accountDelete);
      expect(request.headers['Authorization'], isNotNull);
      expect(request.headers['x-printine-request'], '1');
      expect(request.method, 'POST');
      expect(request.data, {
        'email': 'buyer@example.com',
        'currentPassword': 'password',
        'confirmation': 'DELETE'
      });
      await reply.future;
      return response({'ok': true, 'deleted': true});
    };
    String? cleanedOwner;
    session.onAccountDeleted = (id) async => cleanedOwner = id;
    final deletion = session.deleteAccount(
        expectedCustomerId: 'customer1',
        email: 'buyer@example.com',
        currentPassword: 'password');
    await Future<void>.delayed(Duration.zero);
    expect(store.value, isNotNull);
    expect(session.isAuthenticated, isTrue);
    expect(session.isSubmitting.value, isTrue);
    await expectLater(
        session.deleteAccount(
            expectedCustomerId: 'customer1', email: 'buyer@example.com'),
        throwsA(isA<ApiException>()));
    await expectLater(
        session.login(email: 'other@example.com', password: 'password'),
        throwsA(isA<ApiException>()));
    reply.complete();
    await deletion;
    expect(cleanedOwner, 'customer1');
    expect(session.isAuthenticated, isFalse);
    expect(session.isSubmitting.value, isFalse);
    expect(store.value, isNull);
    expect(access.tokenFor('P12345678'), isNull);
    expect(
        adapter.requests.where(
            (r) => r.path == ApiEndpoints.accountDelete && r.method == 'POST'),
        hasLength(1));
  });

  test(
      'wrong password and malformed success retain the session and never claim deletion',
      () async {
    final store = MemorySecureStore();
    final adapter = Adapter((_) async => response(pair('a')));
    final api = client(store, adapter);
    await signIn(api);
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    final saved = store.value;
    var cleanups = 0;
    session.onAccountDeleted = (_) async {
      cleanups++;
    };
    for (final status in [403, 200]) {
      adapter.handler = (_) async => response(
          status == 200 ? {'ok': true} : {'error': 'private details'},
          status: status);
      await expectLater(
          session.deleteAccount(
              expectedCustomerId: 'customer1',
              email: 'buyer@example.com',
              currentPassword: 'bad'),
          throwsA(isA<ApiException>()));
      expect(store.value, saved);
      expect(session.isAuthenticated, isTrue);
      expect(cleanups, 0);
      expect(session.isSubmitting.value, isFalse);
    }
  });

  test(
      'cleanup failure after a server confirmation still clears identity and has a distinct result',
      () async {
    final store = MemorySecureStore();
    final adapter = Adapter((_) async => response(pair('a')));
    final api = client(store, adapter);
    await signIn(api);
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    adapter.handler = (_) async => response({'ok': true, 'deleted': true});
    session.onAccountDeleted = (_) async {
      throw StateError('storage unavailable');
    };
    await expectLater(
        session.deleteAccount(
            expectedCustomerId: 'customer1',
            email: 'buyer@example.com',
            currentPassword: 'password'),
        throwsA(isA<AccountDeletedCleanupException>()));
    expect(session.isAuthenticated, isFalse);
    expect(store.value, isNull);
  });

  test('an old deletion screen cannot target a different account', () async {
    final store = MemorySecureStore();
    final adapter = Adapter((_) async => response(pair('a')));
    final api = client(store, adapter);
    await signIn(api);
    final session =
        SessionService(unprotectedAccountRepository(api), api.sessionTransport);
    final reads = adapter.requests.length;
    await expectLater(
        session.deleteAccount(
            expectedCustomerId: 'other-customer', email: 'buyer@example.com'),
        throwsA(isA<ApiException>()));
    expect(adapter.requests.length, reads);
    expect(store.value, isNotNull);
  });
}
