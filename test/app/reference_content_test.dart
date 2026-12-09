import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/routes/app_routes.dart';
import 'package:printine/app/modules/information/information_view.dart';
import '../support/fake_catalog_repository.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

void main() {
  tearDown(Get.reset);
  const headings = {
    'help': ['Here for the little things.', '每个小问题，都值得回答。'],
    'faq': ['A little clarity.', '把问题，说清楚。'],
    'about': ['A little more you.', '让日常，多一点你的风格。'],
    'story': ['Small ideas. Good things.', '小小灵感，也能成为好物。'],
    'shopping': ['Shopping policy.', '购物政策。'],
    'returns': ['A thoughtful result.', '关于成品与退换。'],
    'privacy': ['Your ideas stay yours.', '关于你的资料与设计。'],
    'terms': ['A little understanding.', '使用这份体验之前。'],
    'productShipping': ['A little on delivery.', '关于配送的一点说明。'],
  };
  for (final locale in ['en', 'zh']) {
    testWidgets('$locale content pages load at narrow width without demo copy',
        (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dependencies = await createTestDependencies(
          repository: FakeCatalogRepository(
              categories: testCategories, products: testProducts));
      await tester.pumpWidget(PrintineApp(dependencies: dependencies));
      await tester.pumpAndSettle();
      Get.updateLocale(Locale(locale, locale == 'zh' ? 'CN' : 'US'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => UiV1Reference.presentation);
      for (final page in headings.entries) {
        Get.toNamed(AppRoutes.info(page.key));
        await tester.pump();
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();
        expect(find.text(page.value[locale == 'en' ? 0 : 1]), findsOneWidget,
            reason: page.key);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull, reason: page.key);
        Get.back<void>();
        await tester.pumpAndSettle();
      }
      Get.toNamed(AppRoutes.info('unknown-content'));
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(find.text(locale == 'en' ? 'A little off the path.' : '好像走错了一小步。'),
          findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
  test(
      'production content contains no prototype notices or sample policy dates',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final content =
        jsonDecode(File('assets/ui_v1/content.json').readAsStringSync());
    String text(dynamic n) =>
        n is String ? n : (n['children'] as List).map(text).join(' ');
    for (final pages in (content as Map).values) {
      for (final page in (pages as Map).entries) {
        expect(
            text(page.value),
            isNot(matches(RegExp(
                r'\bdemo\b|\bprototype\b|\bsample\b|演示|示例|本地预览|不发送账号密码|不会提交真实订单',
                caseSensitive: false))),
            reason: page.key.toString());
      }
    }
  });
}
