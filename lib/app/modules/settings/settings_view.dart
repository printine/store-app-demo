import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../core/network/api_exception.dart';
import '../../core/services/session_service.dart';
import '../../routes/app_routes.dart';
import '../../shared/app_assets.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_notice.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../shell/shell_controller.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});
  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  late final SessionService session;
  late final Worker _identityWorker;
  bool _confirming = false, _signingOut = false;
  bool _returnQueued = false, _returned = false;

  @override
  void initState() {
    super.initState();
    session = Get.find<SessionService>();
    _identityWorker = ever(session.customer, (customer) {
      if (customer == null) _returnToAccount();
    });
  }

  void _returnToAccount() {
    if (!mounted || session.isAuthenticated || _returnQueued || _returned) {
      return;
    }
    _returnQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _returnQueued = false;
      if (!mounted || session.isAuthenticated || _returned) return;
      // Child flows (for example account deletion) own their own completion.
      if (!_signingOut && ModalRoute.of(context)?.isCurrent != true) return;
      _returned = true;
      if (Get.isRegistered<ShellController>()) {
        Get.find<ShellController>().selectTab(ShellController.youTab);
      }
      Get.until(
          (route) => route.settings.name == AppRoutes.main || route.isFirst);
      if (Get.currentRoute != AppRoutes.main) {
        Get.offAllNamed(AppRoutes.main);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!session.isAuthenticated && Get.isRegistered<ShellController>()) {
            Get.find<ShellController>().selectTab(ShellController.youTab);
          }
        });
      }
    });
  }

  Future<void> _signOut() async {
    if (_confirming || _signingOut || !session.isAuthenticated) return;
    setState(() => _confirming = true);
    try {
      final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                  title: Text('common.signOut'.tr),
                  content: Text('you.signOutBody'.tr),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text('common.cancel'.tr)),
                    TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: Text('common.signOut'.tr))
                  ]));
      if (confirmed == true && mounted && session.isAuthenticated) {
        setState(() {
          _confirming = false;
          _signingOut = true;
        });
        await session.logout();
      }
    } catch (error) {
      if (mounted) {
        AppNotice.error(localizeApiFailure(error is ApiException
            ? error
            : const ApiException(ApiFailureKind.unknown)));
      }
    } finally {
      _returnToAccount();
      if (mounted) {
        setState(() {
          _confirming = false;
          _signingOut = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _identityWorker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
        topBar: AppTopBar(title: 'settings.title'.tr, showBack: true),
        child: Obx(() => ListView(
                padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
                children: [
                  AppFlowHeading(
                      eyebrow: 'settings.eyebrow'.tr,
                      title: 'settings.heading'.tr,
                      message: 'settings.body'.tr),
                  UiV1Row(
                      key: const ValueKey('settings-profile'),
                      title: ui('Personal information', '个人资料'),
                      subtitle: session.customer.value?.email,
                      icon: AppAssets.iconUser,
                      onTap: () => Get.toNamed(AppRoutes.profile)),
                  UiV1Row(
                      key: const ValueKey('settings-password'),
                      title: ui('Change password', '修改密码'),
                      subtitle: ui('Update your sign-in details', '更新登录密码'),
                      icon: AppAssets.iconLock,
                      onTap: () => Get.toNamed(AppRoutes.password)),
                  UiV1Row(
                      key: const ValueKey('settings-addresses'),
                      title: ui('Shipping addresses', '收货地址'),
                      icon: AppAssets.iconPin,
                      onTap: () => Get.toNamed(AppRoutes.addresses)),
                  SizedBox(height: 40.h),
                  if (session.isAuthenticated)
                    UiV1Row(
                        key: const ValueKey('settings-delete-account'),
                        title: 'deleteAccount.title'.tr,
                        subtitle: 'deleteAccount.settingsSubtitle'.tr,
                        onTap: () => Get.toNamed(AppRoutes.deleteAccount)),
                  SizedBox(height: 16.h),
                  if (session.isAuthenticated)
                    AppButton(
                        label: 'common.signOut'.tr,
                        busy: _signingOut,
                        variant: AppButtonVariant.secondary,
                        expand: true,
                        onPressed:
                            _confirming || _signingOut ? null : _signOut),
                ])));
  }
}
