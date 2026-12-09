import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/models/load_phase.dart';
import '../../core/models/money.dart';
import '../../shared/widgets/commerce/money_text.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../theme/app_colors.dart';
import 'order_detail_controller.dart';
import '../../data/models/store_order.dart';
import '../checkout/payment_widgets.dart';
import '../../routes/app_routes.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../shared/app_assets.dart';
import 'widgets/order_summary_widgets.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';

class OrderDetailView extends StatelessWidget {
  const OrderDetailView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<OrderDetailController>();
    return AppPage(
      topBar: AppTopBar(
        title: 'orders.detailTitle'.tr,
        showBack: true,
      ),
      child: Obx(() {
        if (controller.phase.value == LoadPhase.loading) {
          return const Center(child: AppLoadingState());
        }
        if (controller.phase.value == LoadPhase.error) {
          return AppErrorState(
            title: 'error.title'.tr,
            error: controller.error.value,
            onRetry: controller.load,
          );
        }
        final order = controller.order.value;
        if (order == null) {
          return const SizedBox.shrink();
        }
        return ListView(
          padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
          children: [
            AppFlowHeading(
                eyebrow: 'orders.detailEyebrow'.tr,
                title: 'orders.detailHeading'.tr),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '#${order.orderNo}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Flexible(child: OrderStatusChip(status: order.status)),
              ],
            ),
            SizedBox(height: 4.h),
            Text(
              order.date,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            SizedBox(height: 20.h),
            OrderPaymentPanel(order: order),
            SizedBox(height: 16.h),
            if (order.paymentStatus == OrderPaymentStatus.paid ||
                order.paymentStatus == OrderPaymentStatus.notRequired)
              _OrderProgress(status: order.status),
            _SectionTitle('orders.items'.tr),
            for (final item in order.items)
              OrderItemSummary(item: item, orderNo: order.orderNo),
            SizedBox(height: 20.h),
            _SectionTitle('orders.deliveryAddress'.tr),
            Text(
              '${order.address.recipientName}\n'
              '${order.address.streetLine}\n'
              '${order.address.cityLine}\n'
              '${order.address.country}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            SizedBox(height: 12.h),
            Padding(
              padding: EdgeInsets.symmetric(vertical: 15.h),
              child: Column(
                children: [
                  _amountRow(
                    context,
                    'checkout.subtotal'.tr,
                    Money.usd(order.subtotalMinor),
                  ),
                  SizedBox(height: 7.h),
                  _amountRow(
                    context,
                    'checkout.shipping'.tr,
                    Money.usd(order.shippingMinor),
                  ),
                  Divider(height: 18.h),
                  _amountRow(
                    context,
                    'checkout.total'.tr,
                    Money.usd(order.totalMinor),
                    bold: true,
                  ),
                ],
              ),
            ),
            UiV1Row(
                title: ui('Shipment details', '包裹与物流'),
                subtitle: ui('Fulfillment timeline', '履约进度'),
                icon: AppAssets.iconBox,
                onTap: () => Get.toNamed(AppRoutes.trackingFor(order.orderNo))),
            if (controller.message.value != null) ...[
              SizedBox(height: 10.h),
              Text(
                controller.message.value!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.sageText,
                    ),
              ),
            ],
            if (controller.error.value != null) ...[
              SizedBox(height: 10.h),
              Text(
                localizeApiFailure(controller.error.value),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.error,
                    ),
              ),
            ],
          ],
        );
      }),
    );
  }

  Widget _amountRow(
    BuildContext context,
    String label,
    Money money, {
    bool bold = false,
  }) {
    return Row(
      children: [
        Text(
          label,
          style: bold
              ? Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600)
              : Theme.of(context).textTheme.bodyMedium,
        ),
        const Spacer(),
        MoneyText(
          money,
          style: bold
              ? Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600)
              : Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              letterSpacing: 0,
              fontSize: 16.sp,
              color: AppColors.mutedText,
            ),
      ),
    );
  }
}

class _OrderProgress extends StatelessWidget {
  const _OrderProgress({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final stage = switch (status.trim().toLowerCase()) {
      'order confirmed' => 0,
      'in production' || 'preparing shipment' => 1,
      'shipped' || 'partially shipped' => 2,
      'delivered' => 3,
      _ => null,
    };
    if (stage == null) return const SizedBox.shrink();
    final labels = [
      ui('Confirmed', '已确认'),
      ui('Making', '制作'),
      ui('Shipped', '发货'),
      ui('Delivered', '送达')
    ];
    return Container(
      margin: EdgeInsets.only(bottom: 23.h),
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
          color: const Color(0xFFEDF0E6),
          borderRadius: BorderRadius.circular(8.r)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(ui('Good things take shape.', '好物，正在成形。'),
            style: uiSerif(25, italic: true)),
        SizedBox(height: 18.h),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
                child: Padding(
              padding: EdgeInsets.only(right: i == 3 ? 0 : 5.w),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                        height: 3.h,
                        color: i <= stage
                            ? AppColors.sageText
                            : const Color(0xFFD9DCCD)),
                    SizedBox(height: 6.h),
                    Text(labels[i],
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 13.sp, color: AppColors.mutedText)),
                  ]),
            )),
        ]),
      ]),
    );
  }
}
