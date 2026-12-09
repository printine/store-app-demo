import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/routes/app_routes.dart';
import 'package:printine/app/shared/widgets/foundation/app_button.dart';
import 'package:printine/app/shared/widgets/foundation/app_notice.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fake_repositories.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

void main() {
  tearDown(Get.reset);

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final dependencies = await createTestDependencies(
      repository: FakeCatalogRepository(
          categories: testCategories, products: testProducts),
      accountRepository: FakeAccountRepository(authenticated: true),
    );
    await tester.pumpWidget(PrintineApp(dependencies: dependencies));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'profile save shows a centered success result and dismisses itself',
      (tester) async {
    await pumpApp(tester);
    Get.toNamed(AppRoutes.profile);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, 'Save changes'));
    await tester.pumpAndSettle();
    final message = find.text('profile.saved'.tr);
    expect(message, findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);
    expect(tester.getCenter(message).dx, closeTo(195, 1));
    expect(tester.getCenter(message).dy, inInclusiveRange(382, 482));
    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pumpAndSettle();
    expect(message, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('error text stays readable and does not block navigation',
      (tester) async {
    await pumpApp(tester);
    const message =
        'The connection timed out. Please check your network and try again.';
    AppNotice.error(message);
    await tester.pumpAndSettle();
    expect(find.text(message), findsOneWidget);
    expect(find.byIcon(Icons.highlight_off_rounded), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(message), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('shell-tab-shop')));
    await tester.pumpAndSettle();
    expect(find.text('Find your canvas.'), findsOneWidget);
    expect(find.text(message), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('new information replaces an older result across a route change',
      (tester) async {
    await pumpApp(tester);
    AppNotice.success('Saved successfully');
    await tester.pumpAndSettle();
    Get.toNamed(AppRoutes.profile);
    AppNotice.info('JPEG, PNG or WebP. Up to 10 MiB per image.');
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.profile);
    expect(find.text('Saved successfully'), findsNothing);
    expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
    expect(find.text('JPEG, PNG or WebP. Up to 10 MiB per image.'),
        findsOneWidget);
    await tester.pump(const Duration(milliseconds: 3500));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.info_outline_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a burst of results keeps the most recent message',
      (tester) async {
    await pumpApp(tester);
    AppNotice.success('First result');
    AppNotice.error('Second result');
    AppNotice.info('Latest result');
    await tester.pumpAndSettle();
    expect(find.text('First result'), findsNothing);
    expect(find.text('Second result'), findsNothing);
    expect(find.text('Latest result'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Latest result'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
