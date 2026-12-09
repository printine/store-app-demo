import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/core/storage/storage_keys.dart';
import 'package:printine/app/core/storage/storage_service.dart';
import 'package:printine/app/modules/shell/shell_controller.dart';
import 'package:printine/app/routes/app_routes.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fake_preferences_backend.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

void main() {
  tearDown(() {
    Get.reset();
  });

  Future<FakeCatalogRepository> pumpApp(
    WidgetTester tester, {
    FakePreferencesBackend? backend,
    FakeCatalogRepository? repository,
  }) async {
    final repo = repository ??
        FakeCatalogRepository(
          categories: testCategories,
          products: testProducts,
        );
    final dependencies = await createTestDependencies(
      backend: backend,
      repository: repo,
    );
    await tester.pumpWidget(PrintineApp(dependencies: dependencies));
    await tester.pump();
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('four tabs render and tab content is kept', (tester) async {
    await pumpApp(tester);

    expect(find.textContaining('Everyday things.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Apparel'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Apparel'), findsOneWidget);
    expect(find.text('Mugs'), findsOneWidget);
    expect(find.text('T-Shirts'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('shell-tab-shop')));
    await tester.pumpAndSettle();
    expect(find.text('Find your canvas.'), findsOneWidget);
    expect(find.text('Everyday Canvas Tote'), findsOneWidget);
    expect(find.text('2 items'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('shell-tab-bag')));
    await tester.pumpAndSettle();
    expect(find.text('A little room for something you.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('shell-tab-you')));
    await tester.pumpAndSettle();
    expect(find.text("A place for your ideas."), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('shell-tab-shop')));
    await tester.pumpAndSettle();
    expect(find.text('Everyday Canvas Tote'), findsOneWidget);
  });

  testWidgets('system back from a non-home tab returns to Home',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('shell-tab-you')));
    await tester.pumpAndSettle();
    expect(find.text("A place for your ideas."), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.textContaining('Everyday things.'), findsOneWidget);
    expect(find.text("A place for your ideas."), findsNothing);
  });

  testWidgets(
      'language entries stay hidden while locale persistence is retained',
      (tester) async {
    final backend = FakePreferencesBackend();
    await pumpApp(tester, backend: backend);

    await tester.tap(find.byKey(const ValueKey('shell-tab-you')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('topbar-language')), findsNothing);
    expect(find.byKey(const ValueKey('you-language')), findsNothing);
    Get.toNamed(AppRoutes.language);
    await tester.pumpAndSettle();
    expect(find.text('Your words. Your way.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('language-zh_CN')));
    await tester.pumpAndSettle();

    expect(
      backend.values[StorageKeys.locale],
      'zh_CN',
    );
    expect(find.text('用你熟悉的语言。'), findsOneWidget);
    expect(find.byTooltip('返回'), findsOneWidget);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('topbar-language')), findsNothing);
    expect(find.byKey(const ValueKey('you-language')), findsNothing);
  });

  testWidgets('a persisted Chinese locale is used on relaunch', (tester) async {
    final backend = FakePreferencesBackend(
      initial: {
        StorageKeys.schemaVersion: StorageService.currentSchemaVersion,
        StorageKeys.locale: 'zh_CN',
      },
    );
    await pumpApp(tester, backend: backend);

    expect(find.textContaining('日常好物。'), findsOneWidget);
    expect(find.text('首页'), findsOneWidget);
    expect(find.text('开始定制'), findsOneWidget);
  });

  testWidgets('opening a product routes to its page and back to the shop',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('shell-tab-shop')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Everyday Canvas Tote'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Everyday Canvas Tote'));
    await tester.pumpAndSettle();

    expect(find.text('Personalize'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Add to bag'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Everyday Canvas Tote'), findsOneWidget);
    expect(find.text('Add to bag'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Everyday Canvas Tote'), findsOneWidget);
    expect(find.text('Personalize'), findsNothing);
  });

  testWidgets('settings page hides the language row and keeps a return path',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const ValueKey('shell-tab-you')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('you-settings')), findsNothing);
    Get.toNamed(AppRoutes.settings);
    await tester.pumpAndSettle();
    expect(find.text('The little details.'), findsOneWidget);
    expect(find.text('Language'), findsNothing);
    expect(find.text('English'), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('you-settings')), findsNothing);
    expect(find.text('Your words. Your way.'), findsNothing);
  });

  testWidgets('unknown route shows not-found and can return to the shop',
      (tester) async {
    await pumpApp(tester);

    Get.toNamed('/missing-page');
    await tester.pumpAndSettle();

    expect(find.text('A little off the path.'), findsOneWidget);

    await tester.tap(find.text('Back to the shop'));
    await tester.pumpAndSettle();
    expect(find.text('shop.title'.tr), findsOneWidget);
  });

  testWidgets('empty shop summary can still be pulled to refresh',
      (tester) async {
    final repository = FakeCatalogRepository(
      categories: testCategories,
      products: const [],
    );
    await pumpApp(tester, repository: repository);

    await tester.tap(find.byKey(const ValueKey('shell-tab-shop')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing here just yet.'), findsOneWidget);
    final callsBefore = repository.productCalls;

    await tester.drag(
      find.byType(CustomScrollView),
      const Offset(0, 320),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(repository.productCalls, callsBefore + 1);
    expect(find.text('Nothing here just yet.'), findsOneWidget);
  });

  testWidgets('short shop summary can still be pulled to refresh',
      (tester) async {
    final repository = FakeCatalogRepository(
      categories: testCategories,
      products: oneTestProduct,
    );
    await pumpApp(tester, repository: repository);

    await tester.tap(find.byKey(const ValueKey('shell-tab-shop')));
    await tester.pumpAndSettle();
    expect(find.text('Everyday Canvas Tote'), findsOneWidget);
    final callsBefore = repository.productCalls;

    await tester.drag(
      find.byType(CustomScrollView),
      const Offset(0, 320),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(repository.productCalls, callsBefore + 1);
    expect(find.text('Everyday Canvas Tote'), findsOneWidget);
  });

  testWidgets('bag badge shows 99+ without overflowing', (tester) async {
    await pumpApp(tester);

    Get.find<ShellController>().bagCount.value = 120;
    await tester.pump();

    expect(find.text('99+'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tabs remain usable at 200% system text scaling', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(
      tester.platformDispatcher.clearTextScaleFactorTestValue,
    );

    await pumpApp(tester);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('shell-tab-shop')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.drag(
      find.byType(CustomScrollView),
      const Offset(0, -260),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('shell-tab-bag')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('shell-tab-you')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
