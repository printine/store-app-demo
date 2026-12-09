import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../core/models/money.dart';
import '../../core/services/order_access_service.dart';
import '../../core/services/session_service.dart';
import '../../data/models/store_order.dart';
import '../../data/repositories/order_repository.dart';
import '../../routes/app_routes.dart';
import '../../shared/app_assets.dart';
import '../../shared/form_helpers.dart';
import '../../shared/widgets/commerce/money_text.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_form_field.dart';
import '../../shared/widgets/foundation/app_icon.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../theme/app_colors.dart';
import '../information/information_view.dart';
import '../checkout/payment_widgets.dart';
import 'widgets/order_summary_widgets.dart';

class OrderFlowView extends StatefulWidget {
  const OrderFlowView({super.key, required this.saved});
  final bool saved;
  @override
  State<OrderFlowView> createState() => _OrderFlowViewState();
}

class _OrderFlowViewState extends State<OrderFlowView> {
  late final String number = Get.parameters['orderNo'] ?? '';
  late Future<StoreOrder> request = _fetch();
  Future<StoreOrder> _fetch() => Get.find<OrderRepository>().fetchOrder(number,
      accessToken: Get.find<OrderAccessService>().tokenFor(number));
  @override
  Widget build(BuildContext context) => AppPage(
      topBar: AppTopBar(
          title: widget.saved
              ? ui('Order saved', '订单保存成功')
              : ui('Track shipment', '物流详情'),
          showBack: true),
      child: FutureBuilder<StoreOrder>(
          future: request,
          builder: (context, snapshot) {
            if (snapshot.hasError)
              return AppErrorState(
                  title: 'error.title'.tr,
                  error: null,
                  onRetry: () => setState(() => request = _fetch()));
            final order = snapshot.data;
            if (order == null) return const Center(child: AppLoadingState());
            return ListView(
                padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
                children: widget.saved
                    ? _saved(context, order)
                    : _tracking(context, order));
          }));
  List<Widget> _saved(BuildContext context, StoreOrder order) {
    final token = Get.find<OrderAccessService>().tokenFor(number);
    final confirmed = order.paymentStatus == OrderPaymentStatus.paid ||
        order.paymentStatus == OrderPaymentStatus.notRequired;
    return [
      Center(
          child: Container(
              width: 66.w,
              height: 66.w,
              margin: EdgeInsets.fromLTRB(0, 24.h, 0, 22.h),
              decoration: const BoxDecoration(
                  color: Color(0xFFE4EADC), shape: BoxShape.circle),
              alignment: Alignment.center,
              child: AppIcon(
                  confirmed ? AppAssets.iconCheck : AppAssets.iconBox,
                  size: 28.w,
                  color: AppColors.sageText))),
      AppFlowHeading(
          eyebrow: 'A LITTLE SOMETHING, JUST FOR YOU',
          title: order.paymentStatus == OrderPaymentStatus.paid
              ? ui('Payment received', '支付已确认')
              : confirmed
                  ? ui('Your idea is on its way.', '你的灵感，已妥善收好。')
                  : paymentLabel(order.paymentStatus)),
      OrderPaymentPanel(order: order),
      Row(children: [
        Expanded(
            child: Text('#${order.orderNo}',
                style: Theme.of(context).textTheme.titleMedium)),
        Flexible(child: OrderStatusChip(status: order.status))
      ]),
      for (final item in order.items)
        OrderItemSummary(item: item, orderNo: order.orderNo),
      _total(context, 'checkout.subtotal'.tr, order.subtotalMinor),
      _total(context, 'checkout.shipping'.tr, order.shippingMinor),
      const Divider(),
      _total(context, ui('Total · USD', '合计 · USD'), order.totalMinor),
      if (token != null)
        UiV1Panel(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ui('Keep your order access details', '保留订单访问信息'),
              style: Theme.of(context).textTheme.titleMedium),
          SizedBox(height: 5.h),
          SelectableText('${order.email}\n#${order.orderNo}\n$token',
              style: Theme.of(context).textTheme.bodySmall)
        ])),
      AppButton(
          label: 'checkout.viewOrder'.tr,
          expand: true,
          onPressed: () => Get.toNamed(AppRoutes.orderFor(number))),
      SizedBox(height: 9.h),
      UiV1Link(
          label: ui('Find your next canvas', '继续发现好物'),
          center: true,
          onTap: () => openUiPage('shop')),
    ];
  }

  Widget _total(BuildContext context, String label, int minor) => Padding(
      padding: EdgeInsets.symmetric(vertical: 7.h),
      child: Row(children: [
        Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
        MoneyText(Money.usd(minor),
            style: Theme.of(context).textTheme.bodySmall)
      ]));
  List<Widget> _tracking(BuildContext context, StoreOrder order) => [
        AppFlowHeading(
            eyebrow: 'A LITTLE CLOSER',
            title: ui('Follow your good thing.', '追踪你的小美好。'),
            message: '${ui('Order', '订单')} #${order.orderNo}'),
        for (var i = 0; i < order.fulfillments.length; i++)
          UiV1Panel(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Row(children: [
                  Expanded(
                      child: Text(
                          ui('Parcel ${i + 1} of ${order.fulfillments.length}',
                              '包裹 ${i + 1} / ${order.fulfillments.length}'),
                          style: Theme.of(context).textTheme.titleMedium)),
                  Flexible(
                      child: Text(order.fulfillments[i].status,
                          style: Theme.of(context).textTheme.bodySmall))
                ]),
                SizedBox(height: 10.h),
                for (final tracking in order.fulfillments[i].tracking)
                  SelectableText('${tracking.carrier} · ${tracking.number}',
                      style: Theme.of(context).textTheme.bodyMedium),
                if (order.fulfillments[i].tracking.isEmpty)
                  Text('orders.noTracking'.tr,
                      style: Theme.of(context).textTheme.bodySmall),
              ])),
        if (order.fulfillments.isEmpty)
          UiV1Panel(
              child: Text('orders.noTracking'.tr,
                  style: Theme.of(context).textTheme.bodyMedium)),
        for (final entry in order.timeline)
          Container(
              padding: EdgeInsets.fromLTRB(18.w, 0, 0, 22.h),
              margin: EdgeInsets.only(left: 8.w),
              decoration: const BoxDecoration(
                  border: Border(left: BorderSide(color: AppColors.border))),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.title,
                        style: Theme.of(context).textTheme.titleMedium),
                    SizedBox(height: 5.h),
                    Text(entry.detail,
                        style: Theme.of(context).textTheme.bodySmall)
                  ])),
        AppButton(
            label: ui('Back to order', '返回订单详情'),
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: () => Get.back()),
      ];
}

class OrderClaimView extends StatefulWidget {
  const OrderClaimView({super.key});
  @override
  State<OrderClaimView> createState() => _OrderClaimViewState();
}

class _OrderClaimViewState extends State<OrderClaimView> {
  final form = GlobalKey<FormState>();
  late final number =
      TextEditingController(text: Get.parameters['orderNo'] ?? '');
  late final token = TextEditingController(
      text: Get.find<OrderAccessService>().tokenFor(number.text) ?? '');
  bool busy = false;
  String? error;
  @override
  void dispose() {
    number.dispose();
    token.dispose();
    super.dispose();
  }

  Future<void> _claim() async {
    if (!(form.currentState?.validate() ?? false)) return;
    if (!Get.find<SessionService>().isAuthenticated) {
      Get.toNamed(AppRoutes.login,
          arguments: {'returnTo': AppRoutes.claimFor(number.text)});
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final order = await Get.find<OrderRepository>().claimOrder(
          orderNo: number.text.trim().toUpperCase(),
          accessToken: token.text.trim());
      Get.find<OrderAccessService>().remember(order.orderNo, token.text.trim());
      if (mounted) Get.offNamed(AppRoutes.orderFor(order.orderNo));
    } catch (_) {
      if (mounted) setState(() => error = 'orders.notFound'.tr);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppPage(
      topBar: AppTopBar(title: ui('Save to account', '认领订单'), showBack: true),
      bottomAction: AppButton(
          label: 'orders.claim'.tr,
          expand: true,
          busy: busy,
          onPressed: busy ? null : _claim),
      child: Form(
          key: form,
          child: ListView(
              padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
              children: [
                AppFlowHeading(
                    eyebrow: 'KEEP IT TOGETHER',
                    title: ui('A home for your order.', '把订单，收进你的账户。'),
                    message: ui(
                        'Save a guest order to your account using its access details.',
                        '使用原订单凭据，将游客订单关联到你的账户。')),
                if (!Get.find<SessionService>().isAuthenticated)
                  UiV1Panel(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(ui('Sign in first', '请先登录'),
                            style: Theme.of(context).textTheme.titleMedium),
                        SizedBox(height: 5.h),
                        Text(
                            ui('You’ll need an account with the matching checkout email.',
                                '登录账户的邮箱需与下单邮箱一致。'),
                            style: Theme.of(context).textTheme.bodySmall),
                        UiV1Link(
                            label: 'common.signIn'.tr,
                            onTap: () =>
                                Get.toNamed(AppRoutes.login, arguments: {
                                  'returnTo': AppRoutes.claimFor(number.text)
                                }))
                      ])),
                AppTextField(
                    controller: number,
                    label: 'orders.orderNumber'.tr,
                    validator: requiredValidator),
                AppTextField(
                    controller: token,
                    label: 'orders.accessToken'.tr,
                    validator: requiredValidator),
                UiV1Panel(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(
                          ui('The original checkout email must match.',
                              '需匹配原下单邮箱。'),
                          style: Theme.of(context).textTheme.titleMedium),
                      SizedBox(height: 5.h),
                      Text(
                          ui('Matching an email alone does not grant access. The server also checks the original order credential.',
                              '邮箱匹配本身不授予访问权，服务端还需要验证原订单凭据。'),
                          style: Theme.of(context).textTheme.bodySmall)
                    ])),
                if (error != null)
                  Text(error!,
                      style:
                          TextStyle(fontSize: 14.sp, color: AppColors.error)),
              ])));
}
