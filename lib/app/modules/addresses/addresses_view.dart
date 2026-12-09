import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../data/models/address.dart';
import '../../routes/app_routes.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_notice.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../theme/app_colors.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import 'addresses_controller.dart';
import 'addresses_skeleton.dart';

class AddressesView extends StatelessWidget {
  const AddressesView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AddressesController>();
    final pick = Get.arguments is Map && Get.arguments['pick'] == true;
    return AppPage(
      topBar: AppTopBar(
        title: pick ? ui('Choose address', '选择地址') : 'addresses.title'.tr,
        showBack: true,
      ),
      bottomAction: pick
          ? null
          : AppButton(
              label: 'addresses.add'.tr,
              expand: true,
              onPressed: () => _openForm(context, controller),
            ),
      child: Obx(() {
        return ListView(
          padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
          children: [
            AppFlowHeading(
                eyebrow: 'addresses.eyebrow'.tr,
                title: pick
                    ? ui('Where should it go?', '送到哪里？')
                    : 'addresses.heading'.tr,
                message: 'addresses.body'.tr),
            AppAsyncContent(
              phase: controller.phase.value,
              error: controller.error.value,
              errorTitle: localizeApiFailure(controller.error.value),
              onRetry: controller.load,
              loading: const AddressesListSkeleton(),
              empty: Container(
                width: double.infinity,
                padding: EdgeInsets.all(15.w),
                decoration: BoxDecoration(
                    color: AppColors.softBackdrop,
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(7.r)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('addresses.emptyTitle'.tr,
                          style: Theme.of(context).textTheme.titleMedium),
                      SizedBox(height: 5.h),
                      Text('addresses.emptyBody'.tr,
                          style: Theme.of(context).textTheme.bodySmall),
                    ]),
              ),
              child: Column(
                children: [
                  for (final address in controller.addresses)
                    Padding(
                      padding: EdgeInsets.only(bottom: 12.h),
                      child: _AddressCard(
                        address: address,
                        pick: pick,
                        onUse: () => Get.back(result: address),
                        busy: controller.isMutating.value,
                        onEdit: () =>
                            _openForm(context, controller, address.id),
                        onDefault: () => controller.makeDefault(address),
                        onDelete: () => _confirmDelete(
                          context,
                          controller,
                          address,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(height: 12.h),
            if (pick)
              AppButton(
                  label: 'addresses.add'.tr,
                  expand: true,
                  onPressed: () => _openForm(context, controller)),
          ],
        );
      }),
    );
  }

  /// Opens the add/edit form and refreshes the list only when something was
  /// actually saved. Backing out of the form returns null, and reloading then
  /// would replace the list with loading placeholders for no reason.
  Future<void> _openForm(
    BuildContext context,
    AddressesController controller, [
    String? addressId,
  ]) async {
    final saved = await Get.toNamed(
      addressId == null
          ? AppRoutes.addressNew
          : AppRoutes.addressEdit(addressId),
    );
    if (saved == true) await controller.load();
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AddressesController controller,
    Address address,
  ) async {
    final confirmed = await showUiV1Confirm(context,
        title: 'addresses.deleteTitle'.tr,
        message: 'addresses.deleteBody'.tr,
        confirm: ui('Remove address', '确认删除'));
    if (confirmed == true) {
      final success = await controller.delete(address);
      if (success) {
        AppNotice.success('addresses.deleted'.tr);
      }
    }
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({
    required this.address,
    required this.busy,
    required this.onEdit,
    required this.onDefault,
    required this.onDelete,
    this.pick = false,
    this.onUse,
  });

  final Address address;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDefault;
  final VoidCallback onDelete;
  final bool pick;
  final VoidCallback? onUse;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(15.w),
      decoration: BoxDecoration(
        color: address.isDefault ? const Color(0xFFFCFAF5) : AppColors.paper,
        borderRadius: BorderRadius.circular(7.r),
        border: Border.all(
            color:
                address.isDefault ? const Color(0xFFAB9E84) : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  address.recipientName,
                  style:
                      TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600),
                ),
              ),
              if (address.isDefault)
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 8.w,
                    vertical: 3.h,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.sage,
                    borderRadius: BorderRadius.circular(99.r),
                  ),
                  child: Text(
                    'addresses.default'.tr,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          letterSpacing: 0,
                          fontSize: 11.sp,
                          color: AppColors.sageText,
                        ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            address.streetLine,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(fontSize: 14.sp, height: 1.6),
          ),
          Text(
            address.cityLine,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(fontSize: 14.sp, height: 1.6),
          ),
          Text(
            address.country,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(fontSize: 14.sp, height: 1.6),
          ),
          if (address.phone.isNotEmpty) ...[
            SizedBox(height: 4.h),
            Text(
              address.phone,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          SizedBox(height: 10.h),
          const Divider(),
          Wrap(
            spacing: 12.w,
            children: [
              if (pick)
                TextButton(
                    onPressed: busy ? null : onUse,
                    child: Text(ui('Use this address', '使用此地址'),
                        style: TextStyle(
                            fontSize: 13.sp, color: const Color(0xFF837151)))),
              if (!pick)
                TextButton(
                  onPressed: busy ? null : onEdit,
                  child: Text('common.edit'.tr),
                ),
              if (!pick && !address.isDefault)
                TextButton(
                  onPressed: busy ? null : onDefault,
                  child: Text('addresses.setDefault'.tr),
                ),
              if (!pick)
                TextButton(
                  onPressed: busy ? null : onDelete,
                  child: Text(
                    'common.delete'.tr,
                    style: TextStyle(
                        fontSize: 13.sp, color: const Color(0xFF837151)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
