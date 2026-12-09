import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/core/network/session_transport.dart';
import 'package:printine/app/core/services/cart_service.dart';
import 'package:printine/app/core/services/session_service.dart';
import 'package:printine/app/core/storage/storage_keys.dart';
import 'package:printine/app/core/storage/storage_service.dart';
import 'package:printine/app/data/models/cart_line.dart';

import '../../support/fake_catalog_repository.dart';
import '../../support/fake_preferences_backend.dart';
import '../../support/fake_repositories.dart';
import '../../support/fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(Get.reset);

  test(
      'guest design retries replace one persisted reference without storing its document',
      () async {
    final backend = FakePreferencesBackend();
    final storage = StorageService(backend);
    await storage.init();
    final session =
        Get.put(SessionService(FakeAccountRepository(), SessionTransport()));
    final cart = Get.put(CartService(
        cartRepository: FakeCartRepository(),
        catalogRepository: FakeCatalogRepository(products: testProducts),
        session: session,
        storage: storage));
    final product = testProducts[1];
    final line = CartLine(
        id: 'guest_design',
        productId: product.id,
        variantId: product.variants.first.id,
        quantity: 2,
        designSessionId: 'ec_00000000-0000-4000-8000-000000000001',
        designReference: '1',
        personalizationMode: 'easy_customize');
    expect(
        await cart.addDesign(product, line, mutationId: 'cm_stable'), isTrue);
    expect(
        await cart.addDesign(product, line, mutationId: 'cm_stable'), isTrue);
    expect(cart.lines, hasLength(1));
    expect(cart.itemCount.value, 2);
    final saved = backend.values[StorageKeys.guestCart] as List;
    expect(saved, hasLength(1));
    expect((saved.single as Map)['designSessionId'], line.designSessionId);
    expect((saved.single as Map).containsKey('designData'), isFalse);
  });

  test('guest bag persists and merges into the account after login', () async {
    final backend = FakePreferencesBackend();
    final storage = StorageService(backend);
    await storage.init();
    final account = FakeAccountRepository();
    final session = Get.put(
      SessionService(account, SessionTransport()),
      permanent: true,
    );
    final cartRepository = FakeCartRepository();
    final cart = Get.put(
      CartService(
        cartRepository: cartRepository,
        catalogRepository: FakeCatalogRepository(products: testProducts),
        session: session,
        storage: storage,
      ),
      permanent: true,
    );

    final product = testProducts.first;
    final added = await cart.add(product, product.variants.first, 2);

    expect(added, isTrue);
    expect(cart.guestLines, hasLength(1));
    expect(cart.itemCount.value, 2);
    expect(backend.values[StorageKeys.guestCart], isA<List<Object?>>());

    await session.login(email: 'alex@example.com', password: 'ignored');
    await cart.mergeGuestLines();

    expect(cart.guestLines, isEmpty);
    expect(cart.accountLines, hasLength(1));
    expect(cart.accountLines.single.quantity, 2);
    expect(cart.itemCount.value, 2);
  });

  test('guest quantity and removal update the persisted bag', () async {
    final backend = FakePreferencesBackend();
    final storage = StorageService(backend);
    await storage.init();
    final session = Get.put(
      SessionService(FakeAccountRepository(), SessionTransport()),
      permanent: true,
    );
    final cart = Get.put(
      CartService(
        cartRepository: FakeCartRepository(),
        catalogRepository: FakeCatalogRepository(products: testProducts),
        session: session,
        storage: storage,
      ),
      permanent: true,
    );
    final product = testProducts.first;
    await cart.add(product, product.variants.first, 1);

    await cart.setQuantity(cart.guestLines.single, 3);
    expect(cart.itemCount.value, 3);

    await cart.remove(cart.guestLines.single);
    expect(cart.guestLines, isEmpty);
    expect(backend.values[StorageKeys.guestCart], isEmpty);
  });
}
