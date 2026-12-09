import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/models/money.dart';
import '../../../data/models/store_order.dart';
import '../../../shared/order_status_text.dart';
import '../../../shared/widgets/commerce/money_text.dart';
import '../order_image_preview.dart';
import 'order_item_image.dart';
import '../../../theme/app_colors.dart';

class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final value = status.trim().toLowerCase();
    final shipped =
        ['shipped', 'partially shipped', 'delivered'].contains(value);
    final neutral = ['cancelled', 'needs attention'].contains(value);
    final color = neutral
        ? AppColors.mutedText
        : shipped
            ? AppColors.sageText
            : const Color(0xFF9A713B);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: neutral
            ? AppColors.productSurface
            : shipped
                ? const Color(0xFFE6ECDF)
                : const Color(0xFFF7E9D7),
        borderRadius: BorderRadius.circular(30.r),
      ),
      child: Text(localizeOrderStatus(status),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(fontSize: 12.sp, color: color)),
    );
  }
}

class OrderItemSummary extends StatelessWidget {
  const OrderItemSummary(
      {super.key, required this.item, this.compact = false, this.orderNo});
  final OrderItem item;
  final bool compact;
  final String? orderNo;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: 14.h),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8.r),
              child: SizedBox(
                width: 76.w,
                height: 76.w,
                child: OrderItemImage(
                  title: item.title,
                  imageUrl: item.imageUrl,
                  previewUrl: item.previewUrl,
                  orderNo: orderNo,
                  onTap: (provider, label) => showOrderImagePreview(
                    context,
                    provider: provider,
                    title: label,
                  ),
                ),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(item.title,
                      maxLines: compact ? 2 : null,
                      overflow: compact ? TextOverflow.ellipsis : null,
                      style: TextStyle(
                          fontSize: (compact ? 14 : 16).sp,
                          color: AppColors.ink,
                          height: 1.4,
                          fontWeight: FontWeight.w500)),
                  SizedBox(height: 4.h),
                  Text(
                      [
                        if (item.variant.isNotEmpty) item.variant,
                        'orders.quantity'
                            .trParams({'count': '${item.quantity}'})
                      ].join(' · '),
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(fontSize: 13.sp)),
                  if (!compact && item.previewLabel.isNotEmpty) ...[
                    SizedBox(height: 4.h),
                    Text(item.previewLabel,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(fontSize: 13.sp)),
                  ],
                ])),
            if (!compact) ...[
              SizedBox(width: 8.w),
              MoneyText(Money.usd(item.lineTotalMinor),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.ink)),
            ],
          ],
        ),
      );
}
