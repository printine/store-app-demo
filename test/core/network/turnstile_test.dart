import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:printine/app/core/config/api_endpoints.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/services/session_service.dart';
import 'package:printine/app/core/services/turnstile_service.dart';
import 'package:printine/app/data/repositories/http_account_repository.dart';
import 'package:printine/app/shared/form_helpers.dart';
import 'package:printine/app/translations/app_translations.dart';

import 'token_session_test.dart'
    show Adapter, MemorySecureStore, client, pair, response;

Map<String, Object> config(String action, {bool required = true}) => {
      'required': required,
      'action': action,
      'siteKey': '0x4AAAAAAASyntheticPublicWidget',
      'mode': 'managed',
      'environment': 'production',
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(Get.reset);

  test('disabled verification checks each submission and never opens WebView',
      () async {
    final adapter = Adapter((r) async => r.path == ApiEndpoints.turnstileConfig
        ? response(
            config(r.queryParameters['action'] as String, required: false))
        : response(pair('a')));
    final api = client(MemorySecureStore(), adapter);
    var presented = 0;
    final repo = HttpAccountRepository(api,
        verification: TurnstileService(api, present: (_) async {
          presented++;
          return 'must-not-be-used';
        }));
    await repo.login(email: 'a@example.com', password: 'password-12345');
    await repo.login(email: 'a@example.com', password: 'password-12345');
    expect(presented, 0);
    expect(adapter.requests.map((r) => r.path), [
      ApiEndpoints.turnstileConfig,
      ApiEndpoints.authToken,
      ApiEndpoints.turnstileConfig,
      ApiEndpoints.authToken,
    ]);
    expect(
        adapter.requests
            .where((r) => r.method == 'POST')
            .every((r) => !(r.data as Map).containsKey('turnstileToken')),
        isTrue);
  });

  test(
      'registration and native session exchange get separate scoped fresh tokens',
      () async {
    final store = MemorySecureStore();
    final adapter = Adapter((r) async {
      if (r.path == ApiEndpoints.turnstileConfig) {
        expect(r.headers['Authorization'], isNull);
        return response(config(r.queryParameters['action'] as String));
      }
      final expected = r.path == ApiEndpoints.accountRegister
          ? 'registration-token'
          : 'login-token';
      expect((r.data as Map)['turnstileToken'], expected);
      return response(pair('a'));
    });
    final api = client(store, adapter), challenges = <VerificationChallenge>[];
    final repo = HttpAccountRepository(api,
        verification: TurnstileService(api, present: (challenge) async {
          challenges.add(challenge);
          expect(challenge.page().queryParameters.keys,
              unorderedEquals(['action', 'state', 'lang']));
          return challenge.action == VerificationAction.registration
              ? 'registration-token'
              : 'login-token';
        }));
    await repo.register(
        firstName: 'Alex',
        lastName: 'M',
        email: 'a@example.com',
        password: 'password-12345');
    expect(challenges.map((c) => c.action),
        [VerificationAction.registration, VerificationAction.login]);
    expect(challenges.first.state, isNot(challenges.last.state));
    expect(store.value, isNotNull);
    expect(store.value, isNot(contains('registration-token')));
    expect(store.value, isNot(contains('login-token')));
    expect(adapter.requests.where((r) => r.method == 'POST'), hasLength(2));
  });

  test(
      'cancelling or failing verification sends no credentials and preserves identity',
      () async {
    for (final cancel in [true, false]) {
      final store = MemorySecureStore(),
          adapter = Adapter((r) async => response(config('customer_login')));
      final api = client(store, adapter);
      await api.sessionTransport.tokens!.install(
          pair('a'), await api.sessionTransport.tokens!.beginAuthentication());
      final saved = store.value;
      final repo = HttpAccountRepository(api,
          verification: TurnstileService(api, present: (_) async {
            if (!cancel) throw const VerificationException('expired');
            return null;
          }));
      await expectLater(
          repo.login(
              email: 'private@example.com', password: 'private-password'),
          throwsA(isA<VerificationException>().having(
              (e) => e.reason, 'reason', cancel ? 'cancelled' : 'expired')));
      expect(adapter.requests.every((r) => r.method == 'GET'), isTrue);
      expect(store.value, saved);
    }
  });

  test(
      'unavailable or malformed configuration never falls back to unprotected login',
      () async {
    for (final reply in [
      response({'error': 'offline'}, status: 503),
      response(config('customer_registration')),
      response({...config('customer_login'), 'required': 'false'}),
      response({...config('customer_login'), 'siteKey': ''}),
    ]) {
      final adapter = Adapter((_) async => reply);
      final direct = client(MemorySecureStore(), adapter);
      await expectLater(
          HttpAccountRepository(direct)
              .login(email: 'a@example.com', password: 'password-12345'),
          throwsA(isA<VerificationException>()));
      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.path, ApiEndpoints.turnstileConfig);
    }
  });

  test('every retry obtains a fresh token after server verification rejection',
      () async {
    var posted = 0, opened = 0;
    final adapter = Adapter((r) async {
      if (r.path == ApiEndpoints.turnstileConfig)
        return response(config('customer_login'));
      posted++;
      expect((r.data as Map)['turnstileToken'], 'fresh-$posted');
      return posted == 1
          ? response({
              'code': 'TURNSTILE_VERIFICATION_FAILED',
              'error': 'private provider details'
            }, status: 403)
          : response(pair('a'));
    });
    final api = client(MemorySecureStore(), adapter);
    final repo = HttpAccountRepository(api,
        verification:
            TurnstileService(api, present: (_) async => 'fresh-${++opened}'));
    await expectLater(
        repo.login(email: 'a@example.com', password: 'password-12345'),
        throwsA(isA<VerificationException>()));
    await repo.login(email: 'a@example.com', password: 'password-12345');
    expect(opened, 2);
    expect(posted, 2);
  });

  test(
      'failure of post-registration login reports account created without repeating registration',
      () async {
    final store = MemorySecureStore();
    final adapter = Adapter((r) async => r.path == ApiEndpoints.turnstileConfig
        ? response(config(r.queryParameters['action'] as String))
        : response(pair('a')));
    final api = client(store, adapter);
    final repo = HttpAccountRepository(api,
        verification: TurnstileService(api,
            present: (c) async => c.action == VerificationAction.registration
                ? 'registration-token'
                : null));
    await expectLater(
        repo.register(
            firstName: 'Alex',
            lastName: 'M',
            email: 'a@example.com',
            password: 'password-12345'),
        throwsA(isA<AccountCreatedSignInException>()));
    expect(
        adapter.requests.where((r) => r.path == ApiEndpoints.accountRegister),
        hasLength(1));
    expect(adapter.requests.where((r) => r.path == ApiEndpoints.authToken),
        isEmpty);
    expect(store.value, isNull);
  });

  test(
      'concurrent challenges are refused and the next attempt can run after cancellation',
      () async {
    final adapter = Adapter((_) async => response(config('customer_login')));
    final api = client(MemorySecureStore(), adapter),
        waiting = Completer<String?>();
    final verification = TurnstileService(api, present: (_) => waiting.future);
    final first = verification.tokenFor(VerificationAction.login);
    final failure = expectLater(first, throwsA(isA<VerificationException>()));
    await expectLater(verification.tokenFor(VerificationAction.login),
        throwsA(isA<VerificationException>()));
    waiting.complete(null);
    await failure;
    await expectLater(verification.tokenFor(VerificationAction.login),
        throwsA(isA<VerificationException>()));
    expect(adapter.requests, hasLength(2));
  });

  test('registration and login protection flags work independently', () async {
    for (final registration in [false, true]) {
      for (final login in [false, true]) {
        final adapter = Adapter((r) async =>
            r.path == ApiEndpoints.turnstileConfig
                ? response(config(r.queryParameters['action'] as String,
                    required: r.queryParameters['action'] == 'customer_login'
                        ? login
                        : registration))
                : response(pair('a')));
        final api = client(MemorySecureStore(), adapter),
            presented = <VerificationAction>[];
        final repo = HttpAccountRepository(api,
            verification: TurnstileService(api, present: (c) async {
              presented.add(c.action);
              return 'synthetic-token';
            }));
        await repo.register(
            firstName: 'Alex',
            lastName: 'M',
            email: 'a@example.com',
            password: 'password-12345');
        expect(presented, [
          if (registration) VerificationAction.registration,
          if (login) VerificationAction.login
        ]);
      }
    }
  });

  test('logout during verification cannot submit or restore the old login',
      () async {
    for (final action in VerificationAction.values) {
      final adapter = Adapter(
          (r) async => response(config(r.queryParameters['action'] as String)));
      final api = client(MemorySecureStore(), adapter),
          opened = Completer<void>(),
          waiting = Completer<String?>();
      final repo = HttpAccountRepository(api,
          verification: TurnstileService(api, present: (_) {
            opened.complete();
            return waiting.future;
          }));
      final operation = action == VerificationAction.login
          ? repo.login(email: 'a@example.com', password: 'password-12345')
          : repo.register(
              firstName: 'Alex',
              lastName: 'M',
              email: 'a@example.com',
              password: 'password-12345');
      final failure = expectLater(
          operation,
          throwsA(isA<ApiException>()
              .having((e) => e.kind, 'kind', ApiFailureKind.cancelled)));
      await opened.future;
      await api.sessionTransport.tokens!.clear();
      waiting.complete('synthetic-token');
      await failure;
      expect(adapter.requests.every((r) => r.method == 'GET'), isTrue);
      expect(api.sessionTransport.tokens!.cachedCustomer, isNull);
    }
  });

  test(
      'bridge rejects stale or mismatched actions, malformed tokens and provider errors',
      () {
    final challenge = VerificationChallenge(
        origin: Uri.parse('https://test.printine.dev'),
        action: VerificationAction.login,
        state: 'a' * 32);
    final message = {
      'version': 1,
      'action': 'customer_login',
      'state': 'a' * 32,
      'status': 'success',
      'token': 'fresh-token'
    };
    expect(challenge.readMessage(jsonEncode(message)), 'fresh-token');
    expect(challenge.readMessage(jsonEncode({...message, 'state': 'b' * 32})),
        isNull);
    expect(
        challenge.readMessage(
            jsonEncode({...message, 'action': 'customer_registration'})),
        isNull);
    expect(challenge.readMessage('not json'), isNull);
    expect(challenge.readMessage('[]'), isNull);
    expect(
        challenge.readMessage(jsonEncode({...message, 'status': 'disabled'})),
        isNull);
    for (final token in ['', 'a b', 'a\n', 'x' * 2049]) {
      expect(
          () => challenge.readMessage(jsonEncode({...message, 'token': token})),
          throwsA(isA<VerificationException>()));
    }
    expect(
        () => challenge.readMessage(
            jsonEncode({...message, 'status': 'error', 'reason': 'expired'})),
        throwsA(isA<VerificationException>()
            .having((e) => e.reason, 'reason', 'expired')));
  });

  test(
      'navigation keeps the store host and permits required Cloudflare frames only',
      () {
    final challenge = VerificationChallenge(
        origin: Uri.parse('https://test.printine.dev'),
        action: VerificationAction.login,
        state: 'a' * 32);
    expect(
        challenge.allowsNavigation(challenge.page(), mainFrame: true), isTrue);
    for (final url in [
      'about:blank',
      'file:///private/data',
      'https://evil.example/',
      'https://test.printine.dev/account',
      'https://challenges.cloudflare.com/'
    ]) {
      expect(
          challenge.allowsNavigation(Uri.parse(url), mainFrame: true), isFalse);
    }
    for (final url in [
      'about:blank',
      'about:srcdoc',
      'https://challenges.cloudflare.com/widget'
    ]) {
      expect(
          challenge.allowsNavigation(Uri.parse(url), mainFrame: false), isTrue);
    }
    expect(
        challenge.allowsNavigation(
            Uri.parse('https://challenges.cloudflare.com.evil.example/'),
            mainFrame: false),
        isFalse);
  });

  test(
      'verification errors have localized safe messages instead of invalid credentials',
      () {
    Get.addTranslations(AppTranslations().keys);
    Get.locale = AppTranslations.english;
    final error = ApiException.fromDio(DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.badResponse,
        response: Response(
            requestOptions: RequestOptions(),
            statusCode: 403,
            data: {
              'code': 'TURNSTILE_UNAVAILABLE',
              'error': 'private detail'
            })));
    expect(
        authErrorText(error), contains('Security verification is unavailable'));
    expect(authErrorText(error), isNot(contains('private detail')));
    expect(authErrorText(error, registering: true), isNot(contains('already')));
  });

  test(
      'session stays busy through verification and cancellation leaves it signed out',
      () async {
    final api = client(MemorySecureStore(),
        Adapter((_) async => response(config('customer_login'))));
    final waiting = Completer<String?>();
    final session = SessionService(
        HttpAccountRepository(api,
            verification:
                TurnstileService(api, present: (_) => waiting.future)),
        api.sessionTransport);
    final operation =
        session.login(email: 'a@example.com', password: 'password-12345');
    final failure =
        expectLater(operation, throwsA(isA<VerificationException>()));
    expect(session.isSubmitting.value, isTrue);
    waiting.complete(null);
    await failure;
    expect(session.isSubmitting.value, isFalse);
    expect(session.isAuthenticated, isFalse);
  });
}
