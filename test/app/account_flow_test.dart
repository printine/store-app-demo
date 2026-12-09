import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/routes/app_routes.dart';
import 'package:printine/app/shared/widgets/foundation/app_button.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fake_repositories.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

void main() {
  tearDown(Get.reset);

  Future<void> pumpApp(
    WidgetTester tester, {
    FakeAccountRepository? account,
    FakeOrderRepository? orders,
  }) async {
    final dependencies = await createTestDependencies(
      repository: FakeCatalogRepository(
        categories: testCategories,
        products: testProducts,
      ),
      accountRepository: account ?? FakeAccountRepository(),
      orderRepository: orders ?? FakeOrderRepository(),
    );
    await tester.pumpWidget(PrintineApp(dependencies: dependencies));
    await tester.pump();
    await tester.pumpAndSettle();
  }

  testWidgets('a guest can sign in and see the account greeting',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('shell-tab-you')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back.'), findsWidgets);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'alex@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password-123456');
    await tester.tap(find.widgetWithText(AppButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Hello, Alex.'), findsOneWidget);
    expect(find.text('alex@example.com'), findsOneWidget);
  });

  testWidgets('registration submits without an agreement checkbox',
      (tester) async {
    final account = FakeAccountRepository();
    await pumpApp(tester, account: account);
    Get.toNamed(AppRoutes.register);
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsNothing);
    for (final field in <int, String>{
      0: 'Alex',
      1: 'Morgan',
      2: 'alex@example.com',
      3: 'password-123456',
      4: 'password-123456'
    }.entries) {
      final input = find.byType(TextFormField).at(field.key);
      await tester.ensureVisible(input);
      await tester.enterText(input, field.value);
    }
    await tester.tap(find.widgetWithText(AppButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(account.authenticated, isTrue);
    expect(account.customer.email, 'alex@example.com');
    expect(Get.currentRoute, AppRoutes.main);
  });

  testWidgets('a guest can add a ready product and see it in the bag',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('shell-tab-shop')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Everyday Canvas Tote'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Everyday Canvas Tote'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Add to bag'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to bag'));
    await tester.pumpAndSettle();

    expect(find.text('Everyday Canvas Tote'), findsOneWidget);
    expect(find.text('Added to bag'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('product-bag-shortcut')));
    await tester.pumpAndSettle();
    expect(find.text('1 item'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Continue to checkout'), 250,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    expect(find.text('Continue to checkout'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('guest checkout requests quotes and saves an order',
      (tester) async {
    final orders = FakeOrderRepository();
    await pumpApp(tester, orders: orders);

    await tester.tap(find.byKey(const ValueKey('shell-tab-shop')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Everyday Canvas Tote'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Everyday Canvas Tote'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Add to bag'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to bag'));
    await tester.pumpAndSettle();

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('product-bag-shortcut')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Continue to checkout'), 250,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue to checkout'));
    await tester.pumpAndSettle();

    Future<void> fill(String key, String value) async {
      final field = find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(TextFormField),
      );
      await tester.scrollUntilVisible(
        field,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.enterText(field, value);
      await tester.pump();
    }

    await fill('checkout-email', 'alex@example.com');
    await fill('checkout-first', 'Alex');
    await fill('checkout-last', 'Morgan');
    await fill('checkout-phone', '+1 202 555 0142');
    await fill('checkout-address1', '42 Canvas Lane');
    await fill('checkout-address2', 'Apt 3B');
    await fill('checkout-city', 'Portland');
    await fill('checkout-state', 'OR');
    await fill('checkout-postal', '97205');
    await tester.tap(find.byKey(const ValueKey('checkout-next-0')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Standard delivery'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Standard delivery'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('checkout-next-1')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('checkout-submit')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.byKey(const ValueKey('checkout-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Order saved'), findsOneWidget);
    expect(find.text('#P12345678'), findsOneWidget);
    expect(orders.orders, hasLength(1));
    await tester.pump(const Duration(seconds: 4));
  });
}
