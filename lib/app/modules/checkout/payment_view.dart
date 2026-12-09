import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/services/checkout_payment_service.dart';
import '../../data/models/store_order.dart';
import '../../routes/app_routes.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';

class CheckoutPaymentView extends StatefulWidget {
  const CheckoutPaymentView({super.key});
  @override
  State<CheckoutPaymentView> createState() => _CheckoutPaymentViewState();
}

class _CheckoutPaymentViewState extends State<CheckoutPaymentView> {
  late final service = Get.find<CheckoutPaymentService>();
  late final number = Get.parameters['orderNo'] ?? '';
  Worker? worker;
  bool navigated = false;
  @override
  void initState() {
    super.initState();
    worker = ever(service.phase, (_) => _paid());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await service.ensureReady();
      } catch (_) {
        return;
      }
      if (!mounted || service.active.value?.orderNo != number) return;
      _paid();
      if (service.phase.value == PaymentPhase.paid ||
          service.phase.value == PaymentPhase.expired) return;
      if (Get.arguments is Map && (Get.arguments as Map)['open'] == true) {
        await service.open();
      } else {
        await service.check();
      }
    });
  }

  void _paid() {
    if (!mounted ||
        navigated ||
        service.phase.value != PaymentPhase.paid ||
        service.active.value?.orderNo != number) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          navigated ||
          ModalRoute.of(context)?.isCurrent != true ||
          service.phase.value != PaymentPhase.paid ||
          service.active.value?.orderNo != number) return;
      navigated = true;
      Get.offNamed(AppRoutes.orderSavedFor(number),
          arguments: const {'created': true});
    });
  }

  @override
  void dispose() {
    worker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        final phase = service.phase.value;
        final current = service.active.value;
        final busy = service.busy;
        if (!service.isLoading.value && current?.orderNo != number) {
          return AppPage(
              topBar: AppTopBar(title: ui('Payment', '支付'), showBack: true),
              child: Center(
                  child: Padding(
                      padding: EdgeInsets.all(24.w),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(service.error.value == null
                            ? ui(
                                'Payment information is unavailable for this account.',
                                '当前身份无法查看这笔支付。')
                            : localizeApiFailure(service.error.value)),
                        SizedBox(height: 18.h),
                        AppButton(
                            label: ui('Return to bag', '返回购物车'),
                            onPressed: () => Get.back()),
                      ]))));
        }
        final paid = phase == PaymentPhase.paid ||
            service.order.value?.paymentStatus == OrderPaymentStatus.paid;
        final expired = phase == PaymentPhase.expired;
        return PopScope(
            canPop: !busy,
            child: AppPage(
                topBar: AppTopBar(title: ui('Payment', '支付'), showBack: !busy),
                child: service.isLoading.value
                    ? const Center(child: AppLoadingState())
                    : ListView(
                        padding: EdgeInsets.fromLTRB(20.w, 28.h, 20.w, 32.h),
                        children: [
                            AppFlowHeading(
                                eyebrow: 'STRIPE CHECKOUT',
                                title: paid
                                    ? ui('Payment received', '支付已确认')
                                    : expired
                                        ? ui('Payment not completed', '支付未完成')
                                        : busy
                                            ? ui(
                                                'Confirming your payment…', '正在确认支付…')
                                            : phase == PaymentPhase.processing
                                                ? ui('Payment is processing',
                                                    '支付处理中')
                                                : ui('Complete your payment',
                                                    '完成支付'),
                                message: paid
                                    ? ui('Your payment is confirmed by the store.',
                                        '商店已确认本次支付。')
                                    : expired
                                        ? ui(
                                            'Your bag is still saved. You can return to checkout whenever you’re ready.',
                                            '购物车仍然保留，你可以返回结算重新支付。')
                                        : ui(
                                            'Pay securely on Stripe. Your bag stays here until payment is confirmed.',
                                            '请在 Stripe 安全支付，确认完成前购物车会保留。')),
                            if (current?.orderNo == number) ...[
                              Text('#$number',
                                  style:
                                      Theme.of(context).textTheme.titleMedium),
                              SizedBox(height: 18.h),
                            ],
                            if (busy) const AppLoadingState(),
                            if (service.error.value != null)
                              Padding(
                                  padding: EdgeInsets.only(bottom: 16.h),
                                  child: Text(
                                      localizeApiFailure(service.error.value))),
                            if (current?.orderNo == number &&
                                !expired &&
                                !paid) ...[
                              AppButton(
                                  key: const ValueKey('payment-continue'),
                                  label:
                                      ui('Continue to Stripe', '继续前往 Stripe'),
                                  expand: true,
                                  onPressed: busy ? null : service.open),
                              SizedBox(height: 10.h),
                              AppButton(
                                  key: const ValueKey('payment-check'),
                                  label: ui('Check payment status', '确认支付状态'),
                                  variant: AppButtonVariant.secondary,
                                  expand: true,
                                  onPressed: busy ? null : service.check),
                              SizedBox(height: 14.h),
                              UiV1Link(
                                  label: ui('Cancel payment', '取消支付'),
                                  center: true,
                                  onTap: busy
                                      ? null
                                      : () => unawaited(
                                          service.check(cancel: true))),
                            ],
                            if (paid && phase != PaymentPhase.paid)
                              AppButton(
                                  label: ui('Retry bag update', '重试更新购物车'),
                                  expand: true,
                                  onPressed: busy ? null : service.check),
                            if (expired)
                              AppButton(
                                  key:
                                      const ValueKey('payment-return-checkout'),
                                  label: ui('Return to checkout', '返回结算'),
                                  expand: true,
                                  onPressed: () =>
                                      Get.offNamed(AppRoutes.checkout)),
                            if (current == null)
                              AppButton(
                                  label: ui('Return to bag', '返回购物车'),
                                  onPressed: () => Get.back()),
                          ])));
      });
}
