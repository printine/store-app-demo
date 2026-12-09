import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/data/models/address.dart';
import 'package:printine/app/data/models/cart_line.dart';
import 'package:printine/app/data/models/shipping.dart';
import 'package:printine/app/data/repositories/shipping_repository.dart';
import 'package:printine/app/routes/app_routes.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fake_repositories.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

/// Country repository whose response the test releases by hand.
class _GatedShippingRepository implements ShippingRepository {
  final completer = Completer<List<ShippingCountry>>();
  int calls = 0;

  @override
  Future<List<ShippingCountry>> fetchCountries() {
    calls++;
    return completer.future;
  }

  @override
  Future<ShippingQuotes> createQuotes({
    required List<CartLine> cart,
    required Address destination,
  }) =>
      FakeShippingRepository().createQuotes(cart: cart, destination: destination);

  @override
  Future<ShippingSelection> validate({
    required String quoteId,
    required List<CartLine> cart,
    required Address destination,
  }) =>
      FakeShippingRepository()
          .validate(quoteId: quoteId, cart: cart, destination: destination);
}

void main() {
  tearDown(Get.reset);

  Future<void> openNewAddress(
      WidgetTester tester, ShippingRepository shipping) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final deps = await createTestDependencies(
      repository: FakeCatalogRepository(
          categories: testCategories, products: testProducts),
      accountRepository: FakeAccountRepository(authenticated: true),
      addressRepository: FakeAddressRepository(),
      shippingRepository: shipping,
    );
    await tester.pumpWidget(PrintineApp(dependencies: deps));
    await tester.pumpAndSettle();
    Get.toNamed(AppRoutes.addresses);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a new address'));
    // The country spinner animates until the gated request resolves, so settle
    // is unavailable here; a few pumps are enough for the form to lay out.
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('form renders before the country list resolves',
      (tester) async {
    final shipping = _GatedShippingRepository();
    await openNewAddress(tester, shipping);

    // The country request is still open, yet every field is already on screen.
    expect(shipping.calls, 1);
    expect(find.text('First name *'), findsOneWidget);
    expect(find.text('City *'), findsOneWidget);
    expect(find.byKey(const ValueKey('address-country-trigger')), findsOneWidget);
    expect(find.text('United States'), findsNothing);

    shipping.completer.complete(const [
      ShippingCountry(code: 'US', name: 'United States'),
      ShippingCountry(code: 'CN', name: 'China'),
    ]);
    await tester.pumpAndSettle();

    // The country fills in once the list arrives.
    expect(find.text('United States'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('country list failure keeps the form usable and retryable',
      (tester) async {
    final shipping = _GatedShippingRepository();
    await openNewAddress(tester, shipping);

    shipping.completer.completeError(Exception('offline'));
    await tester.pumpAndSettle();

    expect(find.text('City *'), findsOneWidget);
    expect(find.text('Could not load the country list.'), findsOneWidget);
    final retry = find.byKey(const ValueKey('address-country-retry'));
    expect(retry, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('default-address checkbox stays compact and toggles',
      (tester) async {
    final shipping = _GatedShippingRepository();
    await openNewAddress(tester, shipping);
    shipping.completer.complete(const [
      ShippingCountry(code: 'US', name: 'United States'),
    ]);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();

    final row = find.byKey(const ValueKey('address-default-checkbox'));
    expect(row, findsOneWidget);
    // A Material CheckboxListTile would be 56pt tall with a 40pt tap target.
    // This row is intentionally tighter so the box sits next to its label.
    // A Material CheckboxListTile gives the box a 40pt tap target, which is
    // what made it look detached from its label.
    expect(tester.getSize(find.byType(Checkbox)).width, lessThan(28));

    // The label sits close to the box instead of being pushed away.
    final boxRect = tester.getRect(find.byType(Checkbox));
    final labelRect =
        tester.getRect(find.text('Use as my default address'));
    expect(labelRect.left - boxRect.right, lessThan(12));

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    expect(tester.takeException(), isNull);
  });
}
