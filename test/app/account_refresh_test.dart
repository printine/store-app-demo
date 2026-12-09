import 'dart:async';

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/network/session_transport.dart';
import 'package:printine/app/core/services/session_service.dart';
import 'package:printine/app/data/models/address.dart';
import 'package:printine/app/data/models/customer.dart';
import 'package:printine/app/data/models/store_order.dart';
import 'package:printine/app/data/repositories/address_repository.dart';
import 'package:printine/app/data/repositories/order_repository.dart';
import 'package:printine/app/modules/account/account_view.dart';
import 'package:printine/app/shared/widgets/foundation/app_refresh_view.dart';
import 'package:printine/app/theme/app_theme.dart';
import 'package:printine/app/theme/app_typography.dart';
import 'package:printine/app/translations/app_translations.dart';

import '../support/fake_repositories.dart';
import '../core/network/token_session_test.dart' show MemorySecureStore;

const address = Address(
    id: 'a1',
    firstName: 'Alex',
    lastName: 'M',
    phone: '',
    country: 'US',
    address1: '42 Lane',
    address2: '',
    city: 'Portland',
    state: 'OR',
    postal: '97205',
    isDefault: false);
const order = StoreOrder(
    orderNo: 'P12345678',
    email: 'buyer@example.com',
    date: '',
    status: 'Order confirmed',
    shippingMethod: '',
    items: [],
    subtotalMinor: 0,
    shippingMinor: 0,
    totalMinor: 0,
    address: address,
    fulfillments: [],
    timeline: []);

class AccountRepository extends FakeAccountRepository {
  int reads = 0;
  bool fail = false;
  @override
  Future<Customer> fetchMe() async {
    reads++;
    if (fail) throw const ApiException(ApiFailureKind.network);
    return testCustomer;
  }
}

class OrdersRepository extends FakeOrderRepository {
  int count = 1, reads = 0;
  Completer<List<StoreOrder>>? reply;
  @override
  Future<List<StoreOrder>> fetchAccountOrders() async {
    reads++;
    return reply?.future ?? List.filled(count, order);
  }
}

class AddressesRepository extends FakeAddressRepository {
  int count = 2, reads = 0;
  bool fail = false;
  Completer<List<Address>>? reply;
  @override
  Future<List<Address>> fetchAll() async {
    reads++;
    if (fail) throw const ApiException(ApiFailureKind.network);
    return reply?.future ?? List.filled(count, address);
  }
}

void main() {
  tearDown(Get.reset);
  late SessionService session;
  late AccountRepository account;
  late OrdersRepository orders;
  late AddressesRepository addresses;
  Future<void> pumpAccount(WidgetTester tester,
      {bool guest = false, bool nativeGuest = true}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      tester.view.reset();
    });
    account = AccountRepository();
    orders = OrdersRepository();
    addresses = AddressesRepository();
    final transport = guest && nativeGuest
        ? SessionTransport(tokenStore: MemorySecureStore())
        : SessionTransport();
    await transport.tokens?.initialize();
    session = SessionService(account, transport);
    if (!guest) session.customer.value = testCustomer;
    session.isRestoring.value = false;
    Get.put(session);
    Get.put<OrderRepository>(orders);
    Get.put<AddressRepository>(addresses);
    await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 824),
        fontSizeResolver: AppTypography.fontSizeResolver,
        builder: (_, __) => GetMaterialApp(
            theme: AppTheme.light(),
            locale: AppTranslations.english,
            translations: AppTranslations(),
            home: const Scaffold(body: AccountView()))));
    await tester.pumpAndSettle();
  }

  String count(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(ValueKey(key))).data!;
  AppRefreshView refresh(WidgetTester tester) => tester
      .widget<AppRefreshView>(find.byKey(const ValueKey('account-refresh')));

  testWidgets(
      'the guest page has no pull-to-refresh or private reads',
      (tester) async {
    await pumpAccount(tester, guest: true);
    await tester.drag(find.byKey(const PageStorageKey('account-scroll')),
        const Offset(0, 340));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('account-restoring')), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(account.reads, 0);
    expect(orders.reads, 0);
    expect(addresses.reads, 0);
    expect(find.byKey(const ValueKey('account-refresh')), findsNothing);
  });

  testWidgets(
      'restore retry remains available without guest pull-to-refresh and enables refresh after login',
      (tester) async {
    await pumpAccount(tester, guest: true, nativeGuest: false);
    account.fail = true;
    await session.restore();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('account-restore-error')), findsOneWidget);
    expect(orders.reads, 0);
    expect(addresses.reads, 0);
    expect(find.byKey(const ValueKey('account-refresh')), findsNothing);
    account.fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(session.isAuthenticated, isTrue);
    expect(count(tester, 'account-orders-count'), '01');
    expect(count(tester, 'account-addresses-count'), '02');
    expect(orders.reads, 1);
    expect(addresses.reads, 1);
    expect(find.byKey(const ValueKey('account-refresh')), findsOneWidget);
  });

  testWidgets(
      'pulling the signed-in account refreshes both counts without re-authenticating',
      (tester) async {
    await pumpAccount(tester);
    expect(count(tester, 'account-orders-count'), '01');
    expect(count(tester, 'account-addresses-count'), '02');
    orders.count = 4;
    addresses.count = 3;
    await tester.drag(find.byKey(const PageStorageKey('account-scroll')),
        const Offset(0, 340));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(orders.reads, 2);
    expect(addresses.reads, 2);
    expect(count(tester, 'account-orders-count'), '04');
    expect(count(tester, 'account-addresses-count'), '03');
    expect(account.reads, 0);
    expect(session.customer.value, testCustomer);
  });

  testWidgets(
      'a partial refresh failure retains the previous count and reports failure',
      (tester) async {
    await pumpAccount(tester);
    orders.count = 5;
    addresses.fail = true;
    expect(await refresh(tester).onRefresh(), IndicatorResult.fail);
    await tester.pumpAndSettle();
    expect(count(tester, 'account-orders-count'), '05');
    expect(count(tester, 'account-addresses-count'), '02');
    expect(session.isAuthenticated, isTrue);
  });

  testWidgets(
      'refreshes share in-flight reads and old replies cannot overwrite another account',
      (tester) async {
    await pumpAccount(tester);
    final oldOrders = Completer<List<StoreOrder>>(),
        oldAddresses = Completer<List<Address>>();
    orders.reply = oldOrders;
    addresses.reply = oldAddresses;
    final first = refresh(tester).onRefresh();
    final second = refresh(tester).onRefresh();
    expect(orders.reads, 2);
    expect(addresses.reads, 2);
    orders.reply = null;
    addresses.reply = null;
    orders.count = 3;
    addresses.count = 4;
    session.customer.value = const Customer(
        id: 'other',
        firstName: 'Sam',
        lastName: 'M',
        email: 'sam@example.com',
        phone: '',
        location: '');
    await tester.pumpAndSettle();
    expect(count(tester, 'account-orders-count'), '03');
    expect(count(tester, 'account-addresses-count'), '04');
    oldOrders.complete(List.filled(9, order));
    oldAddresses.complete(List.filled(8, address));
    expect(await first, IndicatorResult.fail);
    expect(await second, IndicatorResult.fail);
    await tester.pumpAndSettle();
    expect(count(tester, 'account-orders-count'), '03');
    expect(count(tester, 'account-addresses-count'), '04');
  });
}
