import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/core/storage/storage_keys.dart';
import 'package:printine/app/core/storage/storage_service.dart';
import 'package:printine/app/theme/app_theme.dart';
import 'package:printine/app/theme/app_typography.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fake_preferences_backend.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

void main() {
  tearDown(Get.reset);

  void useViewport(WidgetTester tester, Size size, {double textScale = 1}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(390, 824),
    double textScale = 1,
    String? localeCode,
  }) async {
    useViewport(tester, size, textScale: textScale);
    final backend = FakePreferencesBackend(
      initial: localeCode == null
          ? null
          : {
              StorageKeys.schemaVersion: StorageService.currentSchemaVersion,
              StorageKeys.locale: localeCode,
            },
    );
    final dependencies = await createTestDependencies(
      backend: backend,
      repository: FakeCatalogRepository(
        categories: testCategories,
        products: testProducts,
      ),
    );
    await tester.pumpWidget(PrintineApp(dependencies: dependencies));
    await tester.pump();
    await tester.pumpAndSettle();
  }

  testWidgets('theme font scaling is applied but bounded by width',
      (tester) async {
    Future<double> bodySizeAt(Size size) async {
      useViewport(tester, size);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 824),
          splitScreenMode: false,
          fontSizeResolver: AppTypography.fontSizeResolver,
          builder: (context, child) => MaterialApp(
            theme: AppTheme.light(),
            home: Builder(
              builder: (context) => Text(
                'body',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final text = tester.widget<Text>(find.text('body'));
      return text.style!.fontSize!;
    }

    final standard = await bodySizeAt(const Size(390, 824));
    final narrow = await bodySizeAt(const Size(320, 568));
    final wide = await bodySizeAt(const Size(844, 390));

    expect(narrow, lessThanOrEqualTo(standard));
    expect(narrow, greaterThanOrEqualTo(standard * 0.89));
    expect(wide, greaterThanOrEqualTo(standard));
    expect(wide, lessThanOrEqualTo(standard * 1.21));
  });

  testWidgets('standard portrait remains usable at 200% text', (tester) async {
    await pumpApp(tester, textScale: 2);
    expect(tester.takeException(), isNull);

    for (final key in ['shop', 'bag', 'you', 'home']) {
      await tester.tap(find.byKey(ValueKey('shell-tab-$key')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('narrow phone with Chinese and 200% text stays laid out',
      (tester) async {
    await pumpApp(
      tester,
      size: const Size(320, 568),
      textScale: 2,
      localeCode: 'zh_CN',
    );
    expect(find.textContaining('日常好物。'), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (final key in ['shop', 'bag', 'you', 'home']) {
      await tester.tap(find.byKey(ValueKey('shell-tab-$key')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('landscape phone keeps top bar and touch targets usable',
      (tester) async {
    await pumpApp(
      tester,
      size: const Size(844, 390),
      textScale: 2,
      localeCode: 'zh_CN',
    );
    expect(find.textContaining('日常好物。'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final topBar = tester.getSize(find.byKey(const ValueKey('topbar')));
    expect(topBar.height, greaterThanOrEqualTo(58));

    expect(find.byKey(const ValueKey('topbar-language')), findsNothing);

    for (final key in ['shop', 'bag', 'you', 'home']) {
      await tester.tap(find.byKey(ValueKey('shell-tab-$key')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
