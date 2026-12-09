import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../checkout/payment_widgets.dart';

import '../../core/models/money.dart';
import '../../data/models/store_order.dart';
import '../../routes/app_routes.dart';
import '../../shared/app_assets.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_icon.dart';
import 'widgets/order_summary_widgets.dart';
import '../../shared/widgets/commerce/money_text.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../theme/app_colors.dart';
import 'orders_controller.dart';
import 'orders_skeleton.dart';

class OrdersView extends StatelessWidget {
  const OrdersView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<OrdersController>();
    return AppPage(
      topBar: AppTopBar(
        title: 'orders.title'.tr,
        showBack: true,
      ),
      child: Obx(
        () => ListView(
          padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
          children: [
            AppFlowHeading(
                eyebrow: 'orders.eyebrow'.tr, title: 'orders.heading'.tr),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final filter in OrderFilter.values)
                  Padding(
                      padding: EdgeInsets.only(right: 7.w),
                      child: ChoiceChip(
                        key: ValueKey('orders-filter-${filter.name}'),
                        label: Text(filter.labelKey.tr),
                        selected: controller.filter.value == filter,
                        showCheckmark: false,
                        onSelected: (_) => controller.filter.value = filter,
                        selectedColor: AppColors.ink,
                        backgroundColor: AppColors.paper,
                        labelStyle: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(
                                color: controller.filter.value == filter
                                    ? AppColors.paper
                                    : AppColors.mutedText,
                                fontSize: 13.sp),
                        side: BorderSide(
                            color: controller.filter.value == filter
                                ? AppColors.ink
                                : AppColors.border),
                        shape: const StadiumBorder(),
                      )),
              ]),
            ),
            SizedBox(height: 12.h),
            AppAsyncContent(
              phase: controller.phase.value,
              error: controller.error.value,
              errorTitle: localizeApiFailure(controller.error.value),
              onRetry: controller.load,
              loading: const OrdersListSkeleton(),
              empty: const _OrdersEmptyState(),
              child: controller.filteredOrders.isEmpty
                  ? const _OrdersEmptyState(filtered: true)
                  : Column(
                      children: [
                        for (final order in controller.filteredOrders)
                          Padding(
                            padding: EdgeInsets.only(bottom: 12.h),
                            child: _OrderCard(order: order),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrdersEmptyState extends StatelessWidget {
  const _OrdersEmptyState({this.filtered = false});
  final bool filtered;

  @override
  Widget build(BuildContext context) => Padding(
        key: ValueKey(filtered ? 'orders-filter-empty' : 'orders-empty'),
        padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 48.h),
        child: Center(
          child: AppIllustration(
            AppAssets.illustrationEmptyOrders,
            width: 180.w,
            height: 144.w,
          ),
        ),
      );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});

  final StoreOrder order;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.r),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Get.toNamed(AppRoutes.orderFor(order.orderNo)),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 15.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                  builder: (context, constraints) => Row(
                        children: [
                          Expanded(
                            child: Text(
                              '#${order.orderNo}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 14.sp,
                                  color: AppColors.ink,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                          SizedBox(width: 10.w),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                                maxWidth: constraints.maxWidth * .48),
                            child: OrderStatusChip(status: order.status),
                          ),
                        ],
                      )),
              SizedBox(height: 6.h),
              Text(
                order.date,
                style:
                    TextStyle(fontSize: 12.sp, color: const Color(0xFFA19075)),
              ),
              if (order.items.isNotEmpty)
                OrderItemSummary(
                    item: order.items.first,
                    compact: true,
                    orderNo: order.orderNo),
              Padding(
                padding: EdgeInsets.only(bottom: 12.h),
                child: Text(paymentLabel(order.paymentStatus),
                    style: Theme.of(context).textTheme.bodySmall),
              ),
              const Divider(height: 1, color: AppColors.border),
              SizedBox(height: 13.h),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      order.itemCount == 1
                          ? 'common.itemCountOne'.tr
                          : 'common.itemCount'
                              .trParams({'count': '${order.itemCount}'}),
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(fontSize: 13.sp),
                    ),
                  ),
                  MoneyText(
                    Money.usd(order.totalMinor),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 16.sp, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
