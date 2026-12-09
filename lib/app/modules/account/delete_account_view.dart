import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../core/services/session_service.dart';
import '../../data/models/customer.dart';
import '../../routes/app_routes.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_form_field.dart';
import '../../shared/widgets/foundation/app_notice.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../theme/app_colors.dart';

class DeleteAccountView extends StatefulWidget {
  const DeleteAccountView({super.key});

  @override
  State<DeleteAccountView> createState() => _DeleteAccountViewState();
}

class _DeleteAccountViewState extends State<DeleteAccountView> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  late final Customer? _account;
  String? _error;
  bool _busy = false, _confirming = false;

  bool get _sameAccount =>
      _account != null &&
      Get.find<SessionService>().customer.value?.id == _account.id;

  @override
  void initState() {
    super.initState();
    _account = Get.find<SessionService>().customer.value;
  }

  Future<void> _submit() async {
    if (_busy || _confirming || !_sameAccount) {
      return;
    }
    if (!(_form.currentState?.validate() ?? false)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _confirming = true);
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text('deleteAccount.confirmTitle'.tr),
              content: Text('deleteAccount.confirmBody'.tr),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text('common.cancel'.tr)),
                TextButton(
                    key: const ValueKey('delete-account-confirm'),
                    style:
                        TextButton.styleFrom(foregroundColor: AppColors.error),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text('deleteAccount.action'.tr)),
              ],
            ));
    if (!mounted) return;
    setState(() => _confirming = false);
    if (confirmed != true || !_sameAccount) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Get.find<SessionService>().deleteAccount(
          expectedCustomerId: _account!.id,
          email: _account.email,
          currentPassword: _password.text);
      _finish();
    } on AccountDeletedCleanupException {
      _finish(cleanupIncomplete: true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error is AccountDeletionReauthenticationException
          ? 'deleteAccount.reauthenticate'.tr
          : error.kind == ApiFailureKind.forbidden
              ? 'deleteAccount.passwordIncorrect'.tr
              : error.kind == ApiFailureKind.notFound
                  ? 'deleteAccount.unavailable'.tr
                  : error.kind == ApiFailureKind.conflict
                      ? 'deleteAccount.changed'.tr
                      : error.kind == ApiFailureKind.network ||
                              error.kind == ApiFailureKind.timeout
                          ? 'deleteAccount.unknownResult'.tr
                          : localizeApiFailure(error));
    } catch (_) {
      if (mounted) setState(() => _error = 'deleteAccount.unknownResult'.tr);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _finish({bool cleanupIncomplete = false}) {
    _password.clear();
    if (!mounted) return;
    Get.until(
        (route) => route.settings.name == AppRoutes.main || route.isFirst);
    if (cleanupIncomplete) {
      AppNotice.info('deleteAccount.cleanupIncomplete'.tr);
    } else {
      AppNotice.success('deleteAccount.success'.tr);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_busy,
        child: AppPage(
          topBar: AppTopBar(
              title: 'deleteAccount.title'.tr,
              showBack: true,
              onBack: () {
                if (!_busy) Get.back();
              }),
          child: Form(
            key: _form,
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
              children: [
                AppFlowHeading(
                    eyebrow: 'deleteAccount.eyebrow'.tr,
                    title: 'deleteAccount.heading'.tr,
                    message: 'deleteAccount.body'.tr),
                Text('deleteAccount.retention'.tr,
                    style: Theme.of(context).textTheme.bodySmall),
                SizedBox(height: 20.h),
                Text(_account?.email ?? '',
                    style: Theme.of(context).textTheme.titleMedium),
                SizedBox(height: 20.h),
                AppTextField(
                    key: const ValueKey('delete-account-password'),
                    controller: _password,
                    label: 'password.current'.tr,
                    obscureText: true,
                    enabled: !_busy,
                    textInputAction: TextInputAction.done,
                    validator: (value) => value == null || value.isEmpty
                        ? 'validation.required'.tr
                        : null),
                if (_error != null)
                  Padding(
                      padding: EdgeInsets.only(bottom: 16.h),
                      child: Text(_error!,
                          key: const ValueKey('delete-account-error'),
                          style: const TextStyle(color: AppColors.error))),
                Theme(
                    data: Theme.of(context).copyWith(
                        colorScheme: Theme.of(context)
                            .colorScheme
                            .copyWith(primary: AppColors.error)),
                    child: AppButton(
                        key: const ValueKey('delete-account-submit'),
                        label: 'deleteAccount.action'.tr,
                        busy: _busy,
                        expand: true,
                        trailing: const SizedBox.shrink(),
                        onPressed: _busy || _confirming ? null : _submit)),
              ],
            ),
          ),
        ),
      );

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }
}
