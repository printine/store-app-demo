import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../routes/app_routes.dart';
import '../../shared/form_helpers.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_form_field.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../theme/app_colors.dart';
import 'auth_controller.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';

class RegisterView extends StatefulWidget {
  const RegisterView({super.key});

  @override
  State<RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<RegisterView> {
  final _formKey = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void initState() {
    super.initState();
    Get.find<AuthController>().reset();
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AuthController>();
    return AppPage(
      topBar: AppTopBar(
        title: 'common.createAccount'.tr,
        showBack: true,
      ),
      bottomAction: Obx(() => AppButton(
            label: 'auth.register'.tr,
            expand: true,
            busy: controller.isBusy,
            onPressed: controller.isBusy
                ? null
                : () async {
                    if (!(_formKey.currentState?.validate() ?? false)) {
                      return;
                    }
                    final success = await controller.register(
                      firstName: _first.text,
                      lastName: _last.text,
                      email: _email.text,
                      password: _password.text,
                    );
                    if (success) _finish();
                  },
          )),
      child: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
          children: [
            AppFlowHeading(
                eyebrow: 'auth.registerEyebrow'.tr,
                title: 'auth.registerHeading'.tr,
                message: 'auth.registerBody'.tr),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _first,
                    label: 'auth.firstName'.tr,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    validator: requiredValidator,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: AppTextField(
                    controller: _last,
                    label: 'auth.lastName'.tr,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    validator: requiredValidator,
                  ),
                ),
              ],
            ),
            AppTextField(
              controller: _email,
              label: 'auth.email'.tr,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              validator: emailValidator,
            ),
            AppTextField(
              controller: _password,
              label: 'auth.password'.tr,
              hint: 'auth.passwordRule'.tr,
              obscureText: true,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              validator: passwordValidator,
            ),
            AppTextField(
              controller: _confirm,
              label: 'auth.confirmPassword'.tr,
              obscureText: true,
              textInputAction: TextInputAction.done,
              validator: (value) {
                if (value != _password.text) {
                  return 'validation.passwordMismatch'.tr;
                }
                return passwordValidator(value);
              },
            ),
            Obx(() {
              final error = controller.error.value;
              if (error == null) return const SizedBox.shrink();
              return Padding(
                padding: EdgeInsets.only(bottom: 14.h),
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: AppColors.errorBackground,
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(
                      color: AppColors.coral.withOpacity(0.35),
                    ),
                  ),
                  child: Text(
                    authErrorText(error, registering: true),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.error,
                        ),
                  ),
                ),
              );
            }),
            UiV1Link(
                label: ui('Already have an account? Sign in', '已有账户？登录'),
                center: true,
                onTap: () =>
                    Get.offNamed(AppRoutes.login, arguments: Get.arguments)),
          ],
        ),
      ),
    );
  }

  void _finish() {
    final arguments = Get.arguments;
    final returnTo = arguments is Map ? arguments['returnTo'] : null;
    if (returnTo is String &&
        returnTo.startsWith('/') &&
        returnTo != AppRoutes.login &&
        returnTo != AppRoutes.register) {
      Get.offNamed(returnTo);
      return;
    }
    if (Get.key.currentState?.canPop() ?? false) {
      Get.back();
    } else {
      Get.offAllNamed(AppRoutes.main);
    }
  }
}
