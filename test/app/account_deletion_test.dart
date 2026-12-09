import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/app.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/services/session_service.dart';
import 'package:printine/app/data/models/customer.dart';
import 'package:printine/app/routes/app_routes.dart';
import 'package:printine/app/shared/widgets/foundation/app_button.dart';
import 'package:printine/app/shared/widgets/foundation/app_states.dart';

import '../support/fake_catalog_repository.dart';
import '../support/fake_repositories.dart';
import '../support/fixtures.dart';
import '../support/test_dependencies.dart';

class DeletionRepository extends FakeAccountRepository {
  DeletionRepository() : super(authenticated: true);
  bool fail = false;
  int deletions = 0, profileReads = 0;
  Completer<void>? reply;
  @override
  Future<Customer> fetchMe() {
    profileReads++;
    return super.fetchMe();
  }

  @override
  Future<void> deleteAccount(
      {required String email, String? currentPassword}) async {
    deletions++;
    expect(email, testCustomer.email);
    expect(currentPassword, 'my-password');
    if (fail) throw const ApiException(ApiFailureKind.forbidden);
    await reply?.future;
    authenticated = false;
  }
}

void main() {
  tearDown(Get.reset);
  Future<void> pumpAccount(
      WidgetTester tester, DeletionRepository account) async {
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
    Get.toNamed(AppRoutes.settings);
    await tester.pumpAndSettle();
    final entry = find.byKey(const ValueKey('settings-delete-account'));
    await tester.ensureVisible(entry);
    final profileReads = account.profileReads;
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.deleteAccount);
    expect(account.profileReads, profileReads);
  }

  Future<void> submit(WidgetTester tester) async {
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('delete-account-submit'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets(
      'requires password and explicit confirmation; cancel sends nothing',
      (tester) async {
    final account = DeletionRepository();
    await pumpAccount(tester, account);
    expect(find.textContaining('does not cancel orders'), findsOneWidget);
    await submit(tester);
    expect(find.text('This field is required.'), findsOneWidget);
    expect(account.deletions, 0);
    await tester.enterText(find.byType(TextFormField), 'my-password');
    await submit(tester);
    expect(
        find.byKey(const ValueKey('delete-account-confirm')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(account.deletions, 0);
    expect(Get.find<SessionService>().isAuthenticated, isTrue);
  });

  testWidgets(
      'incorrect password keeps account; confirmed deletion prevents duplicate submission and returns to guest',
      (tester) async {
    final account = DeletionRepository()..fail = true;
    await pumpAccount(tester, account);
    await tester.enterText(find.byType(TextFormField), 'my-password');
    await submit(tester);
    await tester.tap(find.byKey(const ValueKey('delete-account-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('The current password is incorrect.'), findsOneWidget);
    expect(Get.find<SessionService>().isAuthenticated, isTrue);
    account.fail = false;
    account.reply = Completer<void>();
    await submit(tester);
    await tester.tap(find.byKey(const ValueKey('delete-account-confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final button = tester
        .widget<AppButton>(find.byKey(const ValueKey('delete-account-submit')));
    expect(button.busy, isTrue);
    expect(button.onPressed, isNull);
    expect(Get.find<SessionService>().isAuthenticated, isTrue);
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    expect(Get.currentRoute, AppRoutes.deleteAccount);
    account.reply!.complete();
    await tester.pumpAndSettle();
    expect(account.deletions, 2);
    expect(Get.find<SessionService>().isAuthenticated, isFalse);
    expect(Get.currentRoute, AppRoutes.main);
    expect(find.text('Your account has been deleted.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets(
      'opening deletion immediately shows the password form without loading or account reads',
      (tester) async {
    final account = DeletionRepository();
    await pumpAccount(tester, account);
    expect(
        find.byKey(const ValueKey('delete-account-password')), findsOneWidget);
    expect(find.byType(AppLoadingState), findsNothing);
    expect(find.byType(AppErrorState), findsNothing);
    expect(account.deletions, 0);
    final button = tester
        .widget<AppButton>(find.byKey(const ValueKey('delete-account-submit')));
    expect(button.busy, isFalse);
    expect(button.onPressed, isNotNull);
  });
}
