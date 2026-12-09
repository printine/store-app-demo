import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/bootstrap.dart';
import 'package:printine/app/core/services/cart_service.dart';
import 'package:printine/app/core/services/checkout_payment_service.dart';
import 'package:printine/app/core/services/session_service.dart';
import 'package:printine/app/data/models/store_order.dart';
import 'package:printine/app/routes/app_routes.dart';

import '../../support/fake_catalog_repository.dart';
import '../../support/fixtures.dart';
import '../../support/test_dependencies.dart';
import 'payment_test.dart'
    show
        BrowserFake,
        PaymentsFake,
        OrdersFake,
        SecureMemory,
        line,
        checkoutUrl,
        orderWith;

void main() {
  tearDown(Get.reset);
  late OrdersFake orders;
  late PaymentsFake repo;
  late BrowserFake browser;
  Future<CheckoutPaymentService> pump(WidgetTester tester) async {
    orders = OrdersFake();
    repo = PaymentsFake();
    browser = BrowserFake();
    final secure = <String, SecureMemory>{};
    final base = await createTestDependencies(
        repository: FakeCatalogRepository(products: testProducts));
    final deps = AppDependencies(
        config: base.config,
        storage: base.storage,
        settings: base.settings,
        sessionTransport: base.sessionTransport,
        apiClient: base.apiClient,
        catalogRepository: base.catalogRepository,
        accountRepository: base.accountRepository,
        cartRepository: base.cartRepository,
        addressRepository: base.addressRepository,
        shippingRepository: base.shippingRepository,
        orderRepository: orders,
        paymentRepository: repo,
        paymentBrowser: browser,
        paymentStoreFactory: (owner) =>
            secure.putIfAbsent(owner, SecureMemory.new));
    await tester.pumpWidget(PrintineApp(dependencies: deps));
    await tester.pumpAndSettle();
    final service = Get.find<CheckoutPaymentService>();
    final cart = Get.find<CartService>();
    cart.guestLines.assignAll([line]);
    await cart.setQuantity(line, 2);
    await service.begin(
        OrderCreated(
            order: orders.latest,
            accessToken: 'gst_fixture',
            checkoutUrl: checkoutUrl),
        [line],
        'guest');
    return service;
  }

  testWidgets('pending checkout opens browser once and cancellation keeps bag',
      (tester) async {
    final service = await pump(tester);
    Get.toNamed(AppRoutes.paymentFor('P12345678'),
        arguments: const {'open': true});
    await tester.pumpAndSettle();
    expect(browser.opens, 1);
    expect(find.byKey(const ValueKey('payment-continue')), findsOneWidget);
    repo.cancelling = () async {
      orders.latest = orderWith(OrderPaymentStatus.expired);
      return OrderPaymentStatus.expired;
    };
    await tester.ensureVisible(find.text('Cancel payment'));
    await tester.tap(find.text('Cancel payment'));
    await tester.pumpAndSettle();
    expect(service.phase.value, PaymentPhase.expired);
    expect(find.text('Payment not completed'), findsOneWidget);
    expect(Get.find<CartService>().itemCount.value, 2);
    expect(
        find.byKey(const ValueKey('payment-return-checkout')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
      'paid server confirmation navigates to confirmation without paying again',
      (tester) async {
    final service = await pump(tester);
    orders.latest = orderWith(OrderPaymentStatus.paid);
    Get.toNamed(AppRoutes.paymentFor('P12345678'),
        arguments: const {'open': true});
    await tester.pumpAndSettle();
    expect(service.phase.value, PaymentPhase.paid);
    expect(Get.currentRoute, AppRoutes.orderSavedFor('P12345678'));
    expect(find.text('Payment received'), findsOneWidget);
    expect(find.text('Paid · Stripe test'), findsOneWidget);
    expect(Get.find<CartService>().itemCount.value, 0);
    expect(browser.opens, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('account switch removes controls for the previous guest payment',
      (tester) async {
    await pump(tester);
    Get.toNamed(AppRoutes.paymentFor('P12345678'),
        arguments: const {'open': true});
    await tester.pumpAndSettle();
    await Get.find<SessionService>()
        .login(email: 'alex@example.com', password: 'fixture');
    await tester.pumpAndSettle();
    expect(find.text('Payment information is unavailable for this account.'),
        findsOneWidget);
    expect(find.byKey(const ValueKey('payment-continue')), findsNothing);
    expect(find.text('Payment received'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    // Account switching mounts the signed-in refresh view in the shell beneath
    // this route. Drain EasyRefresh's deferred layout callbacks after disposal.
    await tester.pumpAndSettle();
  });
}
