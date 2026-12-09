import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../routes/app_routes.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../theme/app_colors.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';

class ForgotPasswordView extends StatelessWidget {
  const ForgotPasswordView({super.key});

  @override
  Widget build(BuildContext context) {
    return AppPage(
      topBar: AppTopBar(
        title: 'auth.forgotTitle'.tr,
        showBack: true,
      ),
      child: ListView(
        padding: EdgeInsets.fromLTRB(18.w, 22.h, 18.w, 32.h),
        children: [
          AppFlowHeading(
              eyebrow: 'auth.forgotEyebrow'.tr, title: 'auth.forgotHeading'.tr),
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: AppColors.softBackdrop,
              borderRadius: BorderRadius.circular(7.r),
              border: Border.all(color: AppColors.border),
            ),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  ui('Email password recovery is not available yet.',
                      '目前尚未提供邮件找回密码。'),
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w500)),
              SizedBox(height: 8.h),
              Text(
                  ui('If you can still sign in, update your password in account settings.',
                      '如果仍可登录，可在账户设置中修改密码。'),
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: AppColors.mutedText)),
            ]),
          ),
          SizedBox(height: 24.h),
          AppButton(
            label: ui('Back to sign in', '返回登录'),
            expand: true,
            onPressed: () => Get.offNamed(AppRoutes.login),
          ),
        ],
      ),
    );
  }
}
