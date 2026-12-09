import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/services/checkout_payment_service.dart';
import '../../data/models/store_order.dart';
import '../../routes/app_routes.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';

String paymentLabel(OrderPaymentStatus status) => switch (status) {
      OrderPaymentStatus.notRequired => ui('Not charged', '未收款'),
      OrderPaymentStatus.pending => ui('Awaiting payment', '待支付'),
      OrderPaymentStatus.paid => ui('Paid · Stripe test', '已支付 · Stripe 测试'),
      OrderPaymentStatus.expired => ui('Payment not completed', '支付未完成'),
      OrderPaymentStatus.unknown =>
        ui('Payment status unavailable', '支付状态暂不可用'),
    };

String paymentDetail(OrderPaymentStatus status) => switch (status) {
      OrderPaymentStatus.notRequired =>
        ui('This is a demo checkout. No payment was taken.', '这是演示订单，未收取款项。'),
      OrderPaymentStatus.pending => ui(
          'Payment hasn’t been confirmed yet. Your bag is kept until it is confirmed.',
          '支付尚未确认，购物车会保留到支付完成。'),
      OrderPaymentStatus.paid => ui(
          'Paid with Stripe in test mode. No real money was charged.',
          '已通过 Stripe 测试模式支付，未收取真实款项。'),
      OrderPaymentStatus.expired => ui(
          'This order wasn’t paid. Your bag is still saved.',
          '本次支付未完成，购物车已保留。'),
      OrderPaymentStatus.unknown =>
        ui('Check again for the latest payment status.', '请重试获取最新支付状态。'),
    };

class PendingPaymentBanner extends StatelessWidget {
  const PendingPaymentBanner({super.key});
  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<CheckoutPaymentService>())
      return const SizedBox.shrink();
    final service = Get.find<CheckoutPaymentService>();
    return Obx(() {
      if (!service.hasPending || service.active.value == null)
        return const SizedBox.shrink();
      final number = service.active.value!.orderNo;
      return Padding(
          padding: EdgeInsets.only(bottom: 16.h),
          child: UiV1Panel(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(ui('Your payment is waiting', '还有一笔支付待确认'),
                    style: Theme.of(context).textTheme.titleMedium),
                SizedBox(height: 6.h),
                Text(
                    '#$number · ${ui('Your bag is still saved.', '购物车仍然保留。')}'),
                SizedBox(height: 12.h),
                AppButton(
                    key: const ValueKey('resume-payment'),
                    label: ui('Check payment', '查看支付进度'),
                    variant: AppButtonVariant.secondary,
                    expand: true,
                    onPressed: () => Get.toNamed(AppRoutes.paymentFor(number))),
              ])));
    });
  }
}

class OrderPaymentPanel extends StatelessWidget {
  const OrderPaymentPanel({super.key, required this.order});
  final StoreOrder order;
  @override
  Widget build(BuildContext context) => UiV1Panel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(ui('Payment', '支付'),
            style: Theme.of(context).textTheme.titleMedium),
        SizedBox(height: 6.h),
        Text(paymentLabel(order.paymentStatus)),
        SizedBox(height: 5.h),
        Text(paymentDetail(order.paymentStatus),
            style: Theme.of(context).textTheme.bodySmall),
        if (Get.isRegistered<CheckoutPaymentService>())
          Obx(() {
            final service = Get.find<CheckoutPaymentService>();
            if (service.active.value?.orderNo != order.orderNo ||
                !service.hasPending) return const SizedBox.shrink();
            return Padding(
                padding: EdgeInsets.only(top: 12.h),
                child: AppButton(
                    label: ui('Check payment', '查看支付进度'),
                    variant: AppButtonVariant.secondary,
                    onPressed: () =>
                        Get.toNamed(AppRoutes.paymentFor(order.orderNo))));
          }),
      ]));
}
