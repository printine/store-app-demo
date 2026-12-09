import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/core/config/app_config.dart';
import 'package:printine/app/core/network/api_client.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/network/guest_cookie_jar.dart';
import 'package:printine/app/core/network/session_transport.dart';
import 'package:printine/app/core/services/cart_service.dart';
import 'package:printine/app/core/services/session_service.dart';
import 'package:printine/app/core/storage/storage_keys.dart';
import 'package:printine/app/core/storage/storage_service.dart';
import 'package:printine/app/data/models/cart_line.dart';

import '../../core/network/guest_cookie_jar_test.dart'
    show guestOrigin, guestCookie, guestToken;
import '../../core/network/token_session_test.dart'
    show
        unprotectedAccountRepository,
        MemorySecureStore,
        Adapter,
        response,
        pair;
import '../../support/fake_catalog_repository.dart';
import '../../support/fake_preferences_backend.dart';
import '../../support/fake_repositories.dart';
import '../../support/fixtures.dart';

const designId = 'cd_00000000-0000-4000-8000-000000000001';
CartLine designLine() => CartLine(
    id: 'guest_design',
    productId: testProducts[1].id,
    variantId: testProducts[1].variants.first.id,
    quantity: 2,
    personalizationMode: 'full_custom',
    designSessionId: designId,
    designReference: '7',
    previewUrl: '/api/store/customizations/$designId/preview?revision=7');

Future<(CartService, SessionService, GuestCookieJar)> boot(
    FakePreferencesBackend backend, MemorySecureStore secure,
    {DateTime Function()? now,
    FakeCartRepository? repository,
    bool nativeLogin = false}) async {
  final storage = StorageService(backend);
  await storage.init();
  final jar = GuestCookieJar(origin: guestOrigin, store: secure, now: now);
  final transport =
      SessionTransport(cookieJar: jar, tokenStore: MemorySecureStore());
  final account = nativeLogin
      ? unprotectedAccountRepository(ApiClient(
          config: AppConfig(apiOrigin: guestOrigin),
          sessionTransport: transport,
          dio: Dio()
            ..httpClientAdapter = Adapter((_) async => response(pair('a')))))
      : FakeAccountRepository();
  final session = Get.put(SessionService(account, transport));
  final cart = Get.put(CartService(
      cartRepository: repository ?? FakeCartRepository(),
      catalogRepository: FakeCatalogRepository(products: testProducts),
      session: session,
      storage: storage));
  return (cart, session, jar);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(Get.reset);

  test(
      'a new process restores guest designs, quantities and private preview references',
      () async {
    final backend = FakePreferencesBackend(), secure = MemorySecureStore();
    final (first, _, jar) = await boot(backend, secure);
    await jar.saveFromResponse(guestOrigin, [guestCookie('a')]);
    expect(
        await first.addDesign(testProducts[1], designLine(),
            mutationId: 'cm_stable'),
        isTrue);
    await first.setQuantity(first.lines.single, 3);
    final identity = await jar.identity();
    final plain = jsonEncode(backend.values);
    expect(plain, isNot(contains(guestToken('a'))));
    expect(plain, isNot(contains('design_data')));
    Get.reset();
    final (restored, _, secondJar) = await boot(backend, secure);
    await restored.loadForBag();
    expect(restored.lines.single.designSessionId, designId);
    expect(restored.lines.single.quantity, 3);
    expect(restored.lines.single.previewUrl,
        '/api/store/customizations/$designId/preview?revision=7');
    expect(restored.lines.single.guestIdentityId, identity);
    expect(restored.lines.single.toApiJson().containsKey('guestIdentityId'),
        isFalse);
    expect(await secondJar.identity(), identity);
    expect(restored.guestDesignsUnavailable.value, isFalse);
  });

  test(
      'expired or rotated guest identity retains cart records and blocks stale designs',
      () async {
    final backend = FakePreferencesBackend(), secure = MemorySecureStore();
    var now = DateTime.now().toUtc();
    final (first, _, jar) = await boot(backend, secure, now: () => now);
    await jar.saveFromResponse(guestOrigin, [guestCookie('a')]);
    await first.addDesign(testProducts[1], designLine(),
        mutationId: 'cm_stable');
    await first.add(testProducts.first, testProducts.first.variants.first, 1);
    Get.reset();
    now = now.add(const Duration(days: 31));
    final (restored, _, secondJar) =
        await boot(backend, secure, now: () => now);
    await restored.loadForBag();
    expect(restored.lines, hasLength(2));
    expect(restored.guestDesignsUnavailable.value, isTrue);
    expect(secure.value, isNull);
    await secondJar.saveFromResponse(guestOrigin, [guestCookie('b')]);
    await restored.loadForBag();
    expect(restored.guestDesignsUnavailable.value, isTrue);
    await restored.remove(restored.lines.firstWhere((line) => line.hasDesign));
    expect(restored.lines, hasLength(1));
    expect(restored.guestDesignsUnavailable.value, isFalse);
  });

  test(
      'native login keeps guest designs through token invalidation and merges them once',
      () async {
    final backend = FakePreferencesBackend(),
        secure = MemorySecureStore(),
        repository = FakeCartRepository();
    final (cart, session, jar) =
        await boot(backend, secure, repository: repository, nativeLogin: true);
    await jar.saveFromResponse(guestOrigin, [guestCookie('a')]);
    await cart.addDesign(testProducts[1], designLine(),
        mutationId: 'cm_stable');
    await session.login(
        email: 'buyer@example.com', password: 'entered-password');
    await cart.mergeGuestLines();
    expect(cart.guestLines, isEmpty);
    expect(cart.accountLines.single.designSessionId, designId);
    expect(backend.values[StorageKeys.guestCart], isNull);
    expect(backend.values[StorageKeys.guestCartMerge], isNull);
    final identity = await jar.identity();
    await session.logout();
    await Future<void>.delayed(Duration.zero);
    expect(cart.lines, isEmpty);
    expect(await GuestCookieJar(origin: guestOrigin, store: secure).identity(),
        identity);
    Get.reset();
    final (restored, _, _) = await boot(backend, secure);
    expect(restored.lines, isEmpty);
  });

  test(
      'a lost merge response reuses its persisted identity after process restart',
      () async {
    final backend = FakePreferencesBackend(),
        secure = MemorySecureStore(),
        repository = LostMergeReply();
    final (cart, session, jar) =
        await boot(backend, secure, repository: repository);
    await jar.saveFromResponse(guestOrigin, [guestCookie('a')]);
    await cart.addDesign(testProducts[1], designLine(),
        mutationId: 'cm_stable');
    await session.login(email: 'alex@example.com', password: 'ignored');
    expect(await cart.mergeGuestLines(), isFalse);
    expect(cart.guestLines, hasLength(1));
    final firstId = repository.identities.single;
    Get.reset();
    final (restored, newSession, _) =
        await boot(backend, secure, repository: repository);
    await newSession.login(email: 'alex@example.com', password: 'ignored');
    expect(await restored.mergeGuestLines(), isTrue);
    expect(repository.identities, [firstId, firstId]);
    expect(restored.accountLines, hasLength(1));
    expect(restored.guestLines, isEmpty);
  });
}

class LostMergeReply extends FakeCartRepository {
  final identities = <String>[];
  @override
  Future<List<CartLine>> merge(List<CartLine> lines,
      {required String mutationId}) async {
    identities.add(mutationId);
    if (identities.length == 1) {
      await super.merge(lines, mutationId: mutationId);
      throw const ApiException(ApiFailureKind.network);
    }
    return fetch();
  }
}
