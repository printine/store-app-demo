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

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void initState() {
    super.initState();
    Get.find<AuthController>().reset();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AuthController>();
    return AppPage(
      topBar: AppTopBar(
        title: 'common.signIn'.tr,
        showBack: true,
      ),
      bottomAction: Obx(() => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppButton(
                label: 'auth.signIn'.tr,
                expand: true,
                busy: controller.isBusy,
                onPressed: controller.isBusy
                    ? null
                    : () async {
                        if (!(_formKey.currentState?.validate() ?? false)) {
                          return;
                        }
                        final success = await controller.login(
                          email: _email.text,
                          password: _password.text,
                        );
                        if (success) _finish();
                      },
              ),
              UiV1Link(
                label: 'auth.createAccount'.tr,
                center: true,
                onTap: () =>
                    Get.toNamed(AppRoutes.register, arguments: Get.arguments),
              ),
            ],
          )),
      child: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
          children: [
            AppFlowHeading(
                eyebrow: 'auth.signInEyebrow'.tr,
                title: 'auth.signInTitle'.tr,
                message: 'auth.signInBody'.tr),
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
              obscureText: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              validator: requiredValidator,
            ),
            Obx(() {
              final error = controller.error.value;
              if (error == null) return const SizedBox.shrink();
              return Padding(
                padding: EdgeInsets.only(bottom: 14.h),
                child: _AuthError(message: authErrorText(error)),
              );
            }),
            UiV1Link(
                label: 'auth.forgotLink'.tr,
                onTap: () => Get.toNamed(AppRoutes.forgotPassword)),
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
        returnTo != AppRoutes.login) {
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

class _AuthError extends StatelessWidget {
  const _AuthError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: AppColors.errorBackground,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: AppColors.coral.withOpacity(0.35)),
      ),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.error,
            ),
      ),
    );
  }
}
