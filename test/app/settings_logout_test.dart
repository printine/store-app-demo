import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/core/services/session_service.dart';
import 'package:printine/app/modules/shell/shell_controller.dart';
import 'package:printine/app/routes/app_routes.dart';
import 'package:printine/app/shared/widgets/foundation/app_button.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fake_repositories.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

class LogoutRepository extends FakeAccountRepository {
  LogoutRepository() : super(authenticated: true);
  Completer<void>? revocation;
  int logouts = 0;

  @override
  Future<void> logout() async {
    logouts++;
    authenticated = false;
    if (revocation != null) {
      // Native revoke clears local identity before awaiting the server.
      await Get.find<SessionService>().clearSession();
      await revocation!.future;
    }
  }
}

void main() {
  tearDown(Get.reset);

  Future<void> openSettings(WidgetTester tester, LogoutRepository account,
      {bool fromProfile = false, bool settingsAsRoot = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      tester.view.reset();
    });
    final deps = await createTestDependencies(
        repository: FakeCatalogRepository(
            categories: testCategories, products: testProducts),
        accountRepository: account);
    await tester.pumpWidget(PrintineApp(dependencies: deps));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('shell-tab-you')));
    await tester.pumpAndSettle();
    if (fromProfile) {
      Get.toNamed(AppRoutes.profile);
      await tester.pumpAndSettle();
    }
    if (settingsAsRoot) {
      Get.offAllNamed(AppRoutes.settings);
    } else {
      Get.toNamed(AppRoutes.settings);
    }
    await tester.pumpAndSettle();
    final button = find.widgetWithText(AppButton, 'Sign out');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, 'Sign out')));
    await tester.pumpAndSettle();
  }

  void expectGuestAccount() {
    expect(Get.currentRoute, AppRoutes.main);
    expect(Get.find<SessionService>().isAuthenticated, isFalse);
    expect(
        Get.find<ShellController>().currentTab.value, ShellController.youTab);
    expect(find.widgetWithText(AppButton, 'Sign in'), findsOneWidget);
    expect(find.text('Account settings'), findsNothing);
    expect(Get.key.currentState!.canPop(), isFalse);
  }

  testWidgets('cancelling sign-out keeps the account and settings page',
      (tester) async {
    final account = LogoutRepository();
    await openSettings(tester, account);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(account.logouts, 0);
    expect(Get.find<SessionService>().isAuthenticated, isTrue);
    expect(Get.currentRoute, AppRoutes.settings);
  });

  testWidgets(
      'sign-out returns to guest account and removes older account pages',
      (tester) async {
    final account = LogoutRepository();
    await openSettings(tester, account, fromProfile: true);
    await confirm(tester);
    expect(account.logouts, 1);
    expectGuestAccount();
  });

  testWidgets(
      'cleared local login leaves settings before slow revocation completes',
      (tester) async {
    final account = LogoutRepository()..revocation = Completer<void>();
    await openSettings(tester, account);
    await confirm(tester);
    expect(account.revocation!.isCompleted, isFalse);
    expectGuestAccount();
    // A late revoke response must not pop a newly opened public page.
    Get.toNamed(AppRoutes.orderLookup);
    await tester.pumpAndSettle();
    account.revocation!.complete();
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.orderLookup);
  });

  testWidgets(
      'sign-out recreates guest account if settings has no previous main route',
      (tester) async {
    final account = LogoutRepository();
    await openSettings(tester, account, settingsAsRoot: true);
    await confirm(tester);
    expectGuestAccount();
  });

  testWidgets('a late logout response cannot clear a subsequent sign-in',
      (tester) async {
    final account = LogoutRepository()..revocation = Completer<void>();
    await openSettings(tester, account);
    await confirm(tester);
    expectGuestAccount();
    final session = Get.find<SessionService>();
    await session.login(email: 'alex@example.com', password: 'fixture');
    await tester.pumpAndSettle();
    account.revocation!.complete();
    await tester.pumpAndSettle();
    expect(session.isAuthenticated, isTrue);
    expect(find.text('Hello, Alex.'), findsOneWidget);
  });
}
