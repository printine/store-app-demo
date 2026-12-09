import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/data/models/address.dart';
import 'package:printine/app/routes/app_routes.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fake_repositories.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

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
  isDefault: true,
);

void main() {
  tearDown(Get.reset);

  Future<FakeAddressRepository> openList(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final addressRepository = FakeAddressRepository(addresses: [_address]);
    final deps = await createTestDependencies(
      repository: FakeCatalogRepository(
          categories: testCategories, products: testProducts),
      accountRepository: FakeAccountRepository(authenticated: true),
      addressRepository: addressRepository,
    );
    await tester.pumpWidget(PrintineApp(dependencies: deps));
    await tester.pumpAndSettle();
    Get.toNamed(AppRoutes.addresses);
    await tester.pumpAndSettle();
    return addressRepository;
  }

  testWidgets('backing out of the edit form does not reload the list',
      (tester) async {
    final repo = await openList(tester);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Save address'), findsOneWidget);

    // The form itself reads the address list to find the record it edits; the
    // count after that is the baseline for "did the list page reload".
    final readsAfterFirstLoad = repo.fetchCount;

    // Leave without saving.
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(repo.fetchCount, readsAfterFirstLoad,
        reason: 'an unsaved edit must not trigger a list reload');
    expect(find.text('Alex Morgan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('backing out of the new-address form does not reload the list',
      (tester) async {
    final repo = await openList(tester);
    final readsAfterFirstLoad = repo.fetchCount;

    await tester.tap(find.text('Add a new address'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(repo.fetchCount, readsAfterFirstLoad,
        reason: 'cancelling a new address must not trigger a list reload');
    expect(tester.takeException(), isNull);
  });
}
