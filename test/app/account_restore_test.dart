import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/network/session_transport.dart';
import 'package:printine/app/core/services/session_service.dart';
import 'package:printine/app/data/models/customer.dart';
import 'package:printine/app/data/repositories/address_repository.dart';
import 'package:printine/app/data/repositories/order_repository.dart';
import 'package:printine/app/modules/account/account_view.dart';
import 'package:printine/app/theme/app_theme.dart';
import 'package:printine/app/theme/app_typography.dart';
import 'package:printine/app/translations/app_translations.dart';

import '../core/network/token_session_test.dart' show MemorySecureStore, pair;
import '../support/fake_repositories.dart';

class DelayedAccountRepository extends FakeAccountRepository {
  Completer<Customer> reply = Completer<Customer>();
  int fetches = 0;
  @override
  Future<Customer> fetchMe() {
    fetches++;
    return reply.future;
  }
}

void main() {
  tearDown(Get.reset);

  Future<void> showAccount(WidgetTester tester, SessionService session) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      tester.view.reset();
    });
    Get.put(session);
    Get.put<OrderRepository>(FakeOrderRepository());
    Get.put<AddressRepository>(FakeAddressRepository());
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 824),
      fontSizeResolver: AppTypography.fontSizeResolver,
      builder: (_, __) => GetMaterialApp(
        theme: AppTheme.light(),
        locale: AppTranslations.english,
        translations: AppTranslations(),
        home: const Scaffold(body: AccountView()),
      ),
    ));
    await tester.pump();
  }

  testWidgets('unknown session stays loading until the server confirms a guest',
      (tester) async {
    final account = DelayedAccountRepository();
    final session = SessionService(account, SessionTransport());
    final restoring = session.restore();
    await showAccount(tester, session);
    expect(find.byKey(const ValueKey('account-restoring')), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);

    account.reply
        .completeError(const ApiException(ApiFailureKind.unauthorized));
    await restoring;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('account-restoring')), findsNothing);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets(
      'a known native guest renders immediately without account requests',
      (tester) async {
    final account = DelayedAccountRepository();
    final transport = SessionTransport(tokenStore: MemorySecureStore());
    await transport.tokens!.initialize();
    final session = SessionService(account, transport);
    expect(session.isRestoring.value, isFalse);
    await showAccount(tester, session);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.byKey(const ValueKey('account-restoring')), findsNothing);
    await session.restore();
    await session.restore();
    expect(account.fetches, 0);
    expect(session.lastError.value, isNull);
  });

  testWidgets(
      'a legacy refresh token without a customer snapshot still restores',
      (tester) async {
    final record = pair('a');
    final store = MemorySecureStore()
      ..value = jsonEncode({
        'refreshToken': record['refreshToken'],
        'expiresAt':
            DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch,
      });
    final account = DelayedAccountRepository();
    final transport = SessionTransport(tokenStore: store);
    await transport.tokens!.initialize();
    final session = SessionService(account, transport);
    final restoring = session.restore();
    await showAccount(tester, session);
    expect(find.byKey(const ValueKey('account-restoring')), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
    expect(account.fetches, 1);
    account.reply.complete(testCustomer);
    await restoring;
    await tester.pumpAndSettle();
    expect(find.text('Hello, Alex.'), findsOneWidget);
  });

  testWidgets(
      'a restored account never flashes sign in while validating offline',
      (tester) async {
    final account = DelayedAccountRepository();
    final transport = SessionTransport(tokenStore: MemorySecureStore());
    final tokens = transport.tokens!;
    await tokens.install(pair('a'), await tokens.beginAuthentication());
    final session = SessionService(account, transport);
    final restoring = session.restore();
    await showAccount(tester, session);
    expect(find.text('Hello, Alex.'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);

    account.reply.completeError(const ApiException(ApiFailureKind.network));
    await restoring;
    await tester.pumpAndSettle();
    expect(find.text('Hello, Alex.'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
  });

  testWidgets(
      'a failed legacy restore offers retry instead of treating it as logout',
      (tester) async {
    final account = DelayedAccountRepository();
    final session = SessionService(account, SessionTransport());
    final restoring = session.restore();
    await showAccount(tester, session);
    account.reply.completeError(const ApiException(ApiFailureKind.network));
    await restoring;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('account-restore-error')), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);

    account.reply = Completer<Customer>();
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.byKey(const ValueKey('account-restoring')), findsOneWidget);
    account.reply.complete(testCustomer);
    await tester.pumpAndSettle();
    expect(find.text('Hello, Alex.'), findsOneWidget);
  });
}
