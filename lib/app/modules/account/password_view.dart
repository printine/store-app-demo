import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../routes/app_routes.dart';
import '../../shared/form_helpers.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_notice.dart';
import '../../shared/widgets/foundation/app_form_field.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../theme/app_colors.dart';
import 'password_controller.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';

class PasswordView extends StatefulWidget {
  const PasswordView({super.key});

  @override
  State<PasswordView> createState() => _PasswordViewState();
}

class _PasswordViewState extends State<PasswordView> {
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<PasswordController>();
    return AppPage(
      topBar: AppTopBar(
        title: 'password.title'.tr,
        showBack: true,
      ),
      bottomAction: Obx(() => AppButton(
            label: 'password.update'.tr,
            expand: true,
            busy: controller.isBusy,
            onPressed: controller.isBusy
                ? null
                : () async {
                    if (!(_formKey.currentState?.validate() ?? false)) {
                      return;
                    }
                    if (await controller.submit()) {
                      Get.offNamed(AppRoutes.login);
                      AppNotice.success('password.changed'.tr);
                    }
                  },
          )),
      child: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
          children: [
            AppFlowHeading(
                eyebrow: 'password.eyebrow'.tr,
                title: 'password.heading'.tr,
                message: 'password.body'.tr),
            AppTextField(
              controller: controller.current,
              label: 'password.current'.tr,
              obscureText: true,
              textInputAction: TextInputAction.next,
              validator: requiredValidator,
            ),
            AppTextField(
              controller: controller.next,
              label: 'password.new'.tr,
              hint: ui(
                  '12–128 characters, different from your current password.',
                  '12–128 个字符，且不同于当前密码。'),
              obscureText: true,
              textInputAction: TextInputAction.next,
              validator: passwordValidator,
            ),
            AppTextField(
              controller: controller.confirm,
              label: 'password.confirm'.tr,
              obscureText: true,
              textInputAction: TextInputAction.done,
              validator: (value) {
                if (value != controller.next.text) {
                  return 'validation.passwordMismatch'.tr;
                }
                return passwordValidator(value);
              },
            ),
            Obx(() {
              final error = controller.error.value;
              if (error == null) return const SizedBox.shrink();
              final message = error.kind == ApiFailureKind.forbidden
                  ? 'password.currentIncorrect'.tr
                  : localizeApiFailure(error);
              return Padding(
                padding: EdgeInsets.only(bottom: 14.h),
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                      ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
