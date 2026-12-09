import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../shared/form_helpers.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_notice.dart';
import '../../shared/widgets/foundation/app_form_field.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../theme/app_colors.dart';
import 'profile_controller.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<ProfileController>();
    return AppPage(
      topBar: AppTopBar(
        title: 'profile.title'.tr,
        showBack: true,
      ),
      bottomAction: Obx(() => AppButton(
            label: 'profile.save'.tr,
            expand: true,
            busy: controller.isBusy,
            onPressed: controller.isBusy
                ? null
                : () async {
                    if (!(_formKey.currentState?.validate() ?? false)) {
                      return;
                    }
                    if (await controller.save()) {
                      AppNotice.success('profile.saved'.tr);
                    }
                  },
          )),
      child: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
          children: [
            AppFlowHeading(
                eyebrow: 'profile.eyebrow'.tr,
                title: 'profile.heading'.tr,
                message: 'profile.body'.tr),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppTextField(
                    controller: controller.firstName,
                    label: 'auth.firstName'.tr,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: requiredValidator,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: AppTextField(
                    controller: controller.lastName,
                    label: 'auth.lastName'.tr,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: requiredValidator,
                  ),
                ),
              ],
            ),
            AppTextField(
              controller: controller.email,
              label: 'auth.email'.tr,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: emailValidator,
            ),
            AppTextField(
              controller: controller.phone,
              label: 'profile.phone'.tr,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
            ),
            Obx(() {
              final error = controller.error.value;
              if (error == null) return const SizedBox.shrink();
              return Padding(
                padding: EdgeInsets.only(bottom: 14.h),
                child: Text(
                  localizeApiFailure(error),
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
