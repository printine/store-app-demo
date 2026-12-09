import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/data/models/address.dart';
import 'package:printine/app/data/models/store_order.dart';
import 'package:printine/app/modules/addresses/addresses_controller.dart';
import 'package:printine/app/modules/addresses/addresses_skeleton.dart';
import 'package:printine/app/modules/addresses/addresses_view.dart';
import 'package:printine/app/modules/orders/orders_controller.dart';
import 'package:printine/app/modules/orders/orders_skeleton.dart';
import 'package:printine/app/modules/orders/orders_view.dart';
import 'package:printine/app/shared/widgets/foundation/app_skeleton_shimmer.dart';
import 'package:printine/app/shared/widgets/foundation/app_states.dart';
import 'package:printine/app/theme/app_theme.dart';
import 'package:printine/app/translations/app_translations.dart';

import '../support/fake_repositories.dart';

class PendingOrders extends FakeOrderRepository {
  var pending = Completer<List<StoreOrder>>();
  int calls = 0;
  @override
  Future<List<StoreOrder>> fetchAccountOrders() {
    calls++;
    return pending.future;
  }
}

class PendingAddresses extends FakeAddressRepository {
  var pending = Completer<List<Address>>();
  int calls = 0;
  @override
  Future<List<Address>> fetchAll() {
    calls++;
    return pending.future;
  }
}

const address = Address(
    id: 'adr_test',
    firstName: 'Alex',
    lastName: 'Morgan',
    phone: '123456789',
    country: 'US',
    address1: '42 Canvas Lane',
    address2: '',
    city: 'Portland',
    state: 'OR',
    postal: '97205',
    isDefault: true);
const order = StoreOrder(
    orderNo: 'P12345678',
    email: 'alex@example.com',
    date: 'Oct 29, 2026',
    status: 'In production',
    shippingMethod: 'Standard',
    items: [
      OrderItem(
          title: 'Tote',
          variant: 'Natural',
          quantity: 1,
          unitPriceMinor: 1800,
          previewLabel: '')
    ],
    subtotalMinor: 1800,
    shippingMinor: 600,
    totalMinor: 2400,
    address: address,
    fulfillments: [],
    timeline: []);

void main() {
  tearDown(Get.reset);

  Future<void> mount(WidgetTester tester, bool orders,
      {required PendingOrders orderRepo,
      required PendingAddresses addressRepo,
      bool reducedMotion = false}) async {
    tester.view.physicalSize =
        reducedMotion ? const Size(320, 568) : const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (orders)
      Get.put(OrdersController(orderRepo));
    else
      Get.put(AddressesController(addressRepo));
    await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(390, 824),
        builder: (_, __) => GetMaterialApp(
            translations: AppTranslations(),
            locale: AppTranslations.english,
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                    disableAnimations: reducedMotion,
                    textScaler: TextScaler.linear(reducedMotion ? 2 : 1)),
                child: child!),
            home: orders ? const OrdersView() : const AddressesView())));
    await tester.pump(const Duration(milliseconds: 300));
  }

  for (final orders in [true, false]) {
    final name = orders ? 'orders' : 'addresses';
    final skeleton = orders
        ? find.byType(OrdersListSkeleton)
        : find.byType(AddressesListSkeleton);

    testWidgets(
        '$name uses animated layout placeholders then displays the real list',
        (tester) async {
      final orderRepo = PendingOrders(), addressRepo = PendingAddresses();
      await mount(tester, orders,
          orderRepo: orderRepo, addressRepo: addressRepo);
      expect(skeleton, findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(AppSkeletonShimmer), findsNWidgets(3));
      final before = tester
          .widget<ShaderMask>(find.byType(ShaderMask).first)
          .shaderCallback;
      await tester.pump(const Duration(milliseconds: 350));
      expect(
          tester
              .widget<ShaderMask>(find.byType(ShaderMask).first)
              .shaderCallback,
          isNot(same(before)));
      if (orders) {
        expect(find.byKey(const ValueKey('orders-filter-all')), findsOneWidget);
        orderRepo.pending.complete([order]);
      } else {
        expect(find.text('addresses.add'.tr), findsOneWidget);
        addressRepo.pending.complete([address]);
      }
      await tester.pumpAndSettle();
      expect(skeleton, findsNothing);
      expect(find.text(orders ? '#P12345678' : 'Alex Morgan'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name preserves errors, retry and the true empty state',
        (tester) async {
      final orderRepo = PendingOrders(), addressRepo = PendingAddresses();
      await mount(tester, orders,
          orderRepo: orderRepo, addressRepo: addressRepo);
      const failure = ApiException(ApiFailureKind.network);
      if (orders)
        orderRepo.pending.completeError(failure);
      else
        addressRepo.pending.completeError(failure);
      await tester.pumpAndSettle();
      expect(skeleton, findsNothing);
      expect(find.byType(AppErrorState), findsOneWidget);
      if (orders)
        orderRepo.pending = Completer<List<StoreOrder>>();
      else
        addressRepo.pending = Completer<List<Address>>();
      await tester.tap(find.text('common.retry'.tr));
      await tester.pump();
      expect(skeleton, findsOneWidget);
      if (orders)
        orderRepo.pending.complete([]);
      else
        addressRepo.pending.complete([]);
      await tester.pumpAndSettle();
      expect(skeleton, findsNothing);
      expect(
          orders
              ? find.byKey(const ValueKey('orders-empty'))
              : find.text('addresses.emptyTitle'.tr),
          findsOneWidget);
      expect(orders ? orderRepo.calls : addressRepo.calls, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        '$name fits narrow large-text screens and respects reduced motion',
        (tester) async {
      final orderRepo = PendingOrders(), addressRepo = PendingAddresses();
      await mount(tester, orders,
          orderRepo: orderRepo, addressRepo: addressRepo, reducedMotion: true);
      await tester.scrollUntilVisible(skeleton, 200,
          scrollable: find.byType(Scrollable).first);
      expect(skeleton, findsOneWidget);
      final before = tester
          .widget<ShaderMask>(find.byType(ShaderMask).first)
          .shaderCallback;
      await tester.pump(const Duration(milliseconds: 500));
      expect(
          tester
              .widget<ShaderMask>(find.byType(ShaderMask).first)
              .shaderCallback,
          same(before));
      expect(tester.takeException(), isNull);
      if (orders)
        orderRepo.pending.complete([]);
      else
        addressRepo.pending.complete([]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
