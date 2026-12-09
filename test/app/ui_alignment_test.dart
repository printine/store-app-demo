import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/data/models/address.dart';
import 'package:printine/app/data/models/store_order.dart';
import 'package:printine/app/routes/app_routes.dart';
import 'package:printine/app/shared/widgets/foundation/app_button.dart';
import 'package:printine/app/modules/orders/widgets/order_summary_widgets.dart';
import 'package:printine/app/shared/widgets/foundation/app_image.dart';
import 'package:printine/app/shared/widgets/foundation/app_icon.dart';
import 'package:printine/app/shared/app_assets.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fake_repositories.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

const address = Address(
    id: 'adr_test',
    firstName: 'Alex',
    lastName: 'Morgan',
    phone: '+1 202 555 0142',
    country: 'US',
    address1: '42 Canvas Lane',
    address2: 'Apt 3B',
    city: 'Portland',
    state: 'OR',
    postal: '97205',
    isDefault: true);
StoreOrder order(String number, String status) => StoreOrder(
    orderNo: number,
    email: 'alex@example.com',
    date: 'Oct 23, 2026',
    status: status,
    shippingMethod: 'Standard delivery',
    items: const [
      OrderItem(
          title: 'Everyday Canvas Tote',
          variant: 'Natural',
          quantity: 1,
          unitPriceMinor: 2600,
          previewLabel: 'Make it yours.')
    ],
    subtotalMinor: 2600,
    shippingMinor: 600,
    totalMinor: 3200,
    address: address,
    fulfillments: const [],
    timeline: const []);

void main() {
  tearDown(Get.reset);
  final boundaryKey = GlobalKey();
  Future<void> pump(WidgetTester tester,
      {Size size = const Size(390, 844), List<StoreOrder>? orders}) async {
    const reviewFont = String.fromEnvironment('UI_REVIEW_FONT');
    if (reviewFont.isNotEmpty) {
      await (FontLoader('MaterialIcons')
            ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
          .load();
      for (final family in ['Roboto', 'Arial']) {
        await (FontLoader(family)
              ..addFont(Future.value(
                  ByteData.sublistView(File(reviewFont).readAsBytesSync()))))
            .load();
      }
      final serif = File('/System/Library/Fonts/Supplemental/Georgia.ttf');
      if (serif.existsSync()) {
        await (FontLoader('Georgia')
              ..addFont(
                  Future.value(ByteData.sublistView(serif.readAsBytesSync()))))
            .load();
      }
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final dependencies = await createTestDependencies(
      repository: FakeCatalogRepository(
          categories: testCategories, products: testProducts),
      accountRepository: FakeAccountRepository(authenticated: true),
      addressRepository: FakeAddressRepository(addresses: [address]),
      orderRepository: FakeOrderRepository(
          orders: orders ??
              [
                order('P100284', 'In production'),
                order('P100273', 'Partially shipped'),
                order('P100251', 'Delivered'),
                order('P100240', 'Cancelled')
              ]),
    );
    await tester.pumpWidget(RepaintBoundary(
        key: boundaryKey, child: PrintineApp(dependencies: dependencies)));
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (!const bool.fromEnvironment('UI_REVIEW_CAPTURE')) return;
    await tester.runAsync(() async {
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final directory = Directory('/tmp/printine-ui-review')
        ..createSync(recursive: true);
      File('${directory.path}/$name.png')
          .writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets('order tabs filter real statuses and preserve detail navigation',
      (tester) async {
    await pump(tester);
    Get.toNamed(AppRoutes.orders);
    await tester.pumpAndSettle();
    await capture(tester, 'orders');
    await tester
        .ensureVisible(find.byKey(const ValueKey('orders-filter-shipped')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('orders-filter-shipped')));
    await tester.pumpAndSettle();
    expect(find.text('#P100273'), findsOneWidget);
    expect(find.text('#P100284'), findsNothing);
    expect(find.text('#P100251'), findsNothing);
    await tester.tap(find.text('#P100273'));
    await tester.pumpAndSettle();
    expect(find.text('#P100273'), findsOneWidget);
    expect(find.text('Partially shipped'), findsOneWidget);
    await capture(tester, 'order-detail');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'narrow order cards align status right and show a missing-image placeholder',
      (tester) async {
    const number = 'PMVANQRZG96FA-LONG';
    await pump(tester,
        size: const Size(320, 844),
        orders: [order(number, 'Partially shipped')]);
    Get.toNamed(AppRoutes.orders);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('#$number'));
    await tester.pumpAndSettle();
    final numberRect = tester.getRect(find.text('#$number'));
    final statusRect = tester.getRect(find.byType(OrderStatusChip));
    expect(statusRect.left, greaterThan(numberRect.right));
    expect(statusRect.center.dy, closeTo(numberRect.center.dy, 1));
    final image = tester.widget<AppImage>(find.byType(AppImage));
    expect(image.url, isNull);
    expect(
        find.byWidgetPredicate((widget) =>
            widget is AppIcon && widget.asset == AppAssets.iconImage),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final filtered in [false, true]) {
    testWidgets('empty orders show their illustration (filtered: $filtered)',
        (tester) async {
      await pump(tester,
          orders: filtered ? [order('P100284', 'In production')] : []);
      Get.toNamed(AppRoutes.orders);
      await tester.pumpAndSettle();
      if (filtered) {
        final tab = find.byKey(const ValueKey('orders-filter-delivered'));
        await tester.ensureVisible(tab);
        await tester.tap(tab);
        await tester.pumpAndSettle();
      }
      expect(
          find.byWidgetPredicate((widget) =>
              widget is AppIllustration &&
              widget.asset == AppAssets.illustrationEmptyOrders),
          findsOneWidget);
      expect(
          find.text(filtered ? 'No orders in this stage.' : 'No orders yet.'),
          findsNothing);
      expect(find.text('A LITTLE MOMENT'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'address save stays fixed while fields scroll and validates without saving',
      (tester) async {
    await pump(tester, size: const Size(320, 568));
    Get.toNamed(AppRoutes.addresses);
    await tester.pumpAndSettle();
    await capture(tester, 'addresses');
    await tester.tap(find.widgetWithText(AppButton, 'Add a new address'));
    await tester.pumpAndSettle();
    final button = find.widgetWithText(AppButton, 'Save address');
    final before = tester.getCenter(button);
    await tester.drag(find.byType(ListView).last, const Offset(0, -280));
    await tester.pumpAndSettle();
    expect(tester.getCenter(button), before);
    await capture(tester, 'address-form');
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.addressNew);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile form and fixed save action fit above the keyboard',
      (tester) async {
    await pump(tester);
    Get.toNamed(AppRoutes.profile);
    await tester.pumpAndSettle();
    await capture(tester, 'profile');
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.tap(find.byType(TextFormField).first);
    await tester.pumpAndSettle();
    final save = find.widgetWithText(AppButton, 'Save changes');
    expect(tester.getBottomRight(save).dy, lessThanOrEqualTo(844 - 280));
    await capture(tester, 'profile-keyboard');
    expect(tester.takeException(), isNull);
  });
}
