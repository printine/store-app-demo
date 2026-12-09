import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../routes/app_routes.dart';
import '../../shared/form_helpers.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_form_field.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../theme/app_colors.dart';
import 'order_lookup_controller.dart';

class OrderLookupView extends StatefulWidget {
  const OrderLookupView({super.key});

  @override
  State<OrderLookupView> createState() => _OrderLookupViewState();
}

class _OrderLookupViewState extends State<OrderLookupView> {
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<OrderLookupController>();
    return AppPage(
      topBar: AppTopBar(
        title: 'orders.lookupTitle'.tr,
        showBack: true,
      ),
      bottomAction: Obx(() => AppButton(
            label: 'orders.find'.tr,
            expand: true,
            busy: controller.isSubmitting.value,
            onPressed: controller.isSubmitting.value
                ? null
                : () async {
                    if (!(_formKey.currentState?.validate() ?? false)) {
                      return;
                    }
                    if (await controller.find()) {
                      final order = controller.found.value;
                      if (order != null) {
                        Get.offNamed(AppRoutes.orderFor(order.orderNo));
                      }
                    }
                  },
          )),
      child: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
          children: [
            AppFlowHeading(
                eyebrow: 'orders.lookupEyebrow'.tr,
                title: 'orders.lookupHeading'.tr,
                message: 'orders.lookupBody'.tr),
            AppTextField(
              controller: controller.orderNo,
              label: 'orders.orderNumber'.tr,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
              validator: requiredValidator,
            ),
            AppTextField(
              controller: controller.accessToken,
              label: 'orders.accessToken'.tr,
              textInputAction: TextInputAction.done,
              validator: requiredValidator,
            ),
            Obx(() {
              final error = controller.error.value;
              if (error == null) return const SizedBox.shrink();
              final message = error.kind == ApiFailureKind.notFound
                  ? 'orders.notFound'.tr
                  : localizeApiFailure(error);
              return Padding(
                padding: EdgeInsets.only(bottom: 12.h),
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
