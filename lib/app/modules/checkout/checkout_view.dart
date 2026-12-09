import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../core/models/money.dart';
import '../../core/services/cart_service.dart';
import '../../data/models/address.dart';
import '../../data/models/cart_line.dart';
import '../../data/models/shipping.dart';
import '../../routes/app_routes.dart';
import '../../shared/form_helpers.dart';
import '../../shared/widgets/commerce/money_text.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_form_field.dart';
import '../../shared/widgets/foundation/app_image.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../theme/app_colors.dart';
import '../information/information_view.dart';
import 'checkout_controller.dart';

class CheckoutView extends StatefulWidget {
  const CheckoutView({super.key});
  @override
  State<CheckoutView> createState() => _CheckoutViewState();
}

class _CheckoutViewState extends State<CheckoutView> {
  final _formKey = GlobalKey<FormState>();
  final _scroll = ScrollController();
  int _step = 0;
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _go(int step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _useAddress(CheckoutController controller, Address address) {
    controller.applyAddress(address);
  }

  Future<void> _next(CheckoutController c) async {
    if (c.isSubmissionFrozen.value && _step != 2) {
      _go(2);
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_step == 0) {
      if (c.selectedAddress != null && !c.useNewAddress.value)
        _useAddress(c, c.selectedAddress!);
      if (c.effectiveAddress == null) {
        c.message.value = 'checkout.addressRequired'.tr;
        return;
      }
      _go(1);
      await c.requestQuotes();
      return;
    }
    if (_step == 1) {
      if (c.selectedQuote.value != null) _go(2);
      return;
    }
    final success = await c.placeOrder();
    if (success && c.pendingPaymentOrderNo.value != null) {
      Get.offNamed(AppRoutes.paymentFor(c.pendingPaymentOrderNo.value!),
          arguments: const {'open': true});
    } else if (success && c.createdOrder.value != null)
      Get.offNamed(AppRoutes.orderSavedFor(c.createdOrder.value!.orderNo),
          arguments: const {'created': true});
    else if (c.selectedQuote.value == null && mounted) _go(1);
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<CheckoutController>();
    const eyebrows = ['ALMOST YOURS', 'ON ITS WAY TO YOU', 'ONE LAST LOOK'];
    final headings = [
      ui('Where should we send it?', '送到哪里？'),
      ui('A little anticipation.', '选择你的配送方式。'),
      ui('Made yours. Almost there.', '最后确认一下。')
    ];
    final messages = [
      ui('Add your email and shipping address.', '留下邮箱和收货地址。'),
      ui('Options for your destination and bag.', '根据收货地址与购物车展示配送报价。'),
      ui('Your design, your details, all together.', '设计、地址和金额，都在这里确认。')
    ];
    final titles = [
      ui('Contact & address', '联系与地址'),
      ui('Delivery', '配送方式'),
      ui('Review order', '确认订单')
    ];
    final actions = [
      ui('Continue to delivery', '继续选择配送'),
      ui('Review your order', '确认订单'),
      'checkout.placeOrder'.tr
    ];
    return PopScope(
        canPop: _step == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _step > 0) _go(_step - 1);
        },
        child: AppPage(
          topBar: AppTopBar(
              title: titles[_step],
              showBack: true,
              onBack: () => _step == 0 ? Get.back() : _go(_step - 1)),
          bottomAction: Obx(() => AppButton(
              key: ValueKey(
                  _step == 2 ? 'checkout-submit' : 'checkout-next-$_step'),
              label: controller.isSubmitting.value
                  ? 'checkout.placing'.tr
                  : _step == 2 &&
                          controller.payments?.stripeEnabled.value == true
                      ? ui('Pay', '支付')
                      : actions[_step],
              expand: true,
              busy: controller.isSubmitting.value || controller.isQuoting.value,
              onPressed: controller.isLoading.value ||
                      controller.isSubmitting.value ||
                      controller.isQuoting.value ||
                      (_step == 1 && controller.selectedQuote.value == null)
                  ? null
                  : () => _next(controller))),
          child: Obx(() {
            if (controller.isLoading.value)
              return const Center(child: AppLoadingState());
            final error = controller.error.value;
            if (error != null && controller.countries.isEmpty)
              return AppErrorState(
                  title: 'error.title'.tr,
                  error: error,
                  onRetry: controller.reload);
            return Form(
                key: _formKey,
                child: ListView(
                    controller: _scroll,
                    key: ValueKey('checkout-step-$_step'),
                    cacheExtent: 10000,
                    padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
                    children: [
                      _CheckoutSteps(step: _step),
                      AppFlowHeading(
                          eyebrow: eyebrows[_step],
                          title: headings[_step],
                          message: messages[_step]),
                      if (_step == 0) ...[
                        AppTextField(
                            key: const ValueKey('checkout-email'),
                            controller: controller.email,
                            label: 'checkout.email'.tr,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            validator: emailValidator),
                        if (!controller.isSignedIn)
                          Row(children: [
                            UiV1Link(
                                label: ui('Sign in', '登录'),
                                onTap: () => Get.toNamed(AppRoutes.login)),
                            SizedBox(width: 18.w),
                            UiV1Link(
                                label: ui('Create an account', '创建账户'),
                                onTap: () => Get.toNamed(AppRoutes.register))
                          ]),
                        SizedBox(height: 8.h),
                        if (controller.savedAddresses.isNotEmpty) ...[
                          AppButton(
                              label: ui('Choose a saved address', '选择已保存地址'),
                              variant: AppButtonVariant.secondary,
                              expand: true,
                              onPressed: () async {
                                final address = await Get.toNamed(
                                    AppRoutes.addresses,
                                    arguments: const {'pick': true});
                                if (address is Address)
                                  _useAddress(controller, address);
                              }),
                          SizedBox(height: 15.h),
                        ],
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: AppTextField(
                                key: const ValueKey('checkout-first'),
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
                                key: const ValueKey('checkout-last'),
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
                          key: const ValueKey('checkout-phone'),
                          controller: controller.phone,
                          label: 'addresses.phone'.tr,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                        ),
                        AppDropdownField<String>(
                          key: const ValueKey('checkout-country'),
                          value: controller.countryCode.value,
                          label: 'addresses.country'.tr,
                          items: controller.countries
                              .map(
                                (country) => DropdownMenuItem<String>(
                                  value: country.code,
                                  child: Text(country.name),
                                ),
                              )
                              .toList(growable: false),
                          onChanged: (value) {
                            controller.countryCode.value = value;
                            controller.requestQuotes();
                          },
                          validator: (value) =>
                              value == null ? 'validation.required'.tr : null,
                        ),
                        AppTextField(
                          key: const ValueKey('checkout-address1'),
                          controller: controller.address1,
                          label: 'addresses.address1'.tr,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                          validator: requiredValidator,
                        ),
                        AppTextField(
                          key: const ValueKey('checkout-address2'),
                          controller: controller.address2,
                          label: 'addresses.address2'.tr,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                        ),
                        AppTextField(
                          key: const ValueKey('checkout-city'),
                          controller: controller.city,
                          label: 'addresses.city'.tr,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          validator: requiredValidator,
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: AppTextField(
                                key: const ValueKey('checkout-state'),
                                controller: controller.state,
                                label: 'addresses.state'.tr,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                              ),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: AppTextField(
                                key: const ValueKey('checkout-postal'),
                                controller: controller.postal,
                                label: 'addresses.postal'.tr,
                                textInputAction: TextInputAction.done,
                                validator: requiredValidator,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (_step == 1) ...[
                        UiV1Panel(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(
                                  '${ui('Delivering to', '配送至')} ${controller.effectiveAddress?.city ?? ''}',
                                  style: TextStyle(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w500)),
                              SizedBox(height: 5.h),
                              Text(_addressText(controller.effectiveAddress),
                                  style: Theme.of(context).textTheme.bodySmall),
                              UiV1Link(
                                  label: ui('Change address', '修改地址'),
                                  onTap: () => _go(0))
                            ])),
                        if (controller.isQuoting.value) const AppLoadingState(),
                        if (controller.quotes.value != null)
                          for (final option in controller.quotes.value!.options)
                            Padding(
                                padding: EdgeInsets.only(bottom: 10.h),
                                child: _QuoteCard(
                                    option: option,
                                    selected: controller
                                            .selectedQuote.value?.quoteId ==
                                        option.quoteId,
                                    onTap: () =>
                                        controller.selectQuote(option))),
                        if (!controller.isQuoting.value &&
                            controller.quotes.value == null)
                          AppButton(
                              key: const ValueKey('checkout-quotes'),
                              label: 'checkout.getQuotes'.tr,
                              variant: AppButtonVariant.secondary,
                              expand: true,
                              onPressed: controller.requestQuotes),
                        _Summary(
                            subtotalMinor:
                                controller.quotes.value?.subtotalMinor ??
                                    controller.cartSubtotalMinor ??
                                    0,
                            shippingMinor:
                                controller.selectedQuote.value?.priceMinor),
                      ],
                      if (_step == 2) ...[
                        if (controller.isSubmissionFrozen.value &&
                            !controller.isSubmitting.value)
                          Padding(
                              padding: EdgeInsets.only(bottom: 16.h),
                              child: Text(ui(
                                  'Retry confirms your original order, with the items and delivery details shown below.',
                                  '重试会确认原来的订单，商品与配送信息以下方显示为准。'))),
                        _CheckoutItems(lines: controller.reviewLines),
                        SizedBox(height: 21.h),
                        const Divider(),
                        SizedBox(height: 21.h),
                        Row(children: [
                          Expanded(
                              child: Text(ui('Contact & delivery', '联系与配送'),
                                  style:
                                      Theme.of(context).textTheme.titleMedium)),
                          if (!controller.isSubmissionFrozen.value)
                            UiV1Link(
                                label: ui('Edit', '修改'), onTap: () => _go(0))
                        ]),
                        Text(
                            '${controller.reviewEmail}\n${_addressText(controller.reviewAddress)}',
                            style: Theme.of(context).textTheme.bodyMedium),
                        SizedBox(height: 12.h),
                        Text(controller.reviewShippingName,
                            style: Theme.of(context).textTheme.bodyMedium),
                        _Summary(
                            subtotalMinor: controller.reviewSubtotalMinor,
                            shippingMinor: controller.reviewShippingMinor),
                        UiV1Link(
                            label: ui('Read shopping policy', '阅读购物政策'),
                            onTap: () => openUiPage('shopping'),
                            center: true),
                      ],
                      if (controller.message.value.isNotEmpty)
                        Text(controller.message.value,
                            style: TextStyle(
                                fontSize: 14.sp, color: AppColors.error)),
                      if (error != null)
                        Text(localizeApiFailure(error),
                            style: TextStyle(
                                fontSize: 14.sp, color: AppColors.error)),
                    ]));
          }),
        ));
  }

  String _addressText(Address? a) => a == null
      ? ''
      : '${a.recipientName}\n${a.streetLine}\n${a.cityLine}\n${a.country}';
}

class _CheckoutSteps extends StatelessWidget {
  const _CheckoutSteps({required this.step});
  final int step;
  @override
  Widget build(BuildContext context) => Padding(
      padding: EdgeInsets.only(bottom: 24.h),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < 3; i++)
          Expanded(
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
                width: 16.w,
                height: 16.w,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == step ? AppColors.ink : const Color(0xFFF0EBE2)),
                child: Text(i < step ? '✓' : '${i + 1}',
                    style: TextStyle(
                        fontSize: 12.sp,
                        color: i == step
                            ? AppColors.paper
                            : AppColors.mutedText))),
            SizedBox(width: 5.w),
            Expanded(
                child: Text(
                    [
                      ui('Contact', '联系'),
                      ui('Delivery', '配送'),
                      ui('Review', '确认')
                    ][i],
                    style: TextStyle(
                        fontSize: 12.sp,
                        color:
                            i == step ? AppColors.ink : AppColors.mutedText)))
          ]))
      ]));
}

class _CheckoutItems extends StatelessWidget {
  const _CheckoutItems({required this.lines});
  final List<CartLine> lines;
  @override
  Widget build(BuildContext context) {
    final cart = Get.find<CartService>();
    return Column(children: [
      for (final line in lines)
        Padding(
            padding: EdgeInsets.symmetric(vertical: 12.h),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(5.r),
                  child: SizedBox(
                      width: 58.w,
                      height: 70.w,
                      child: AppImage(
                          url: cart.productFor(line)?.imageUrl,
                          semanticLabel: cart.productFor(line)?.title ?? ''))),
              SizedBox(width: 12.w),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(
                        cart.productFor(line)?.title ?? 'common.unavailable'.tr,
                        style: TextStyle(
                            fontSize: 16.sp, fontWeight: FontWeight.w500)),
                    SizedBox(height: 4.h),
                    Text(
                        '${cart.variantFor(line)?.title ?? ''} · ${'orders.quantity'.trParams({
                              'count': '${line.quantity}'
                            })}',
                        style: TextStyle(
                            fontSize: 13.sp, color: AppColors.mutedText))
                  ])),
              if (cart.variantFor(line) != null)
                MoneyText(
                    Money.usd(
                        cart.variantFor(line)!.priceCents * line.quantity),
                    style: TextStyle(fontSize: 14.sp))
            ]))
    ]);
  }
}

class _QuoteCard extends StatelessWidget {
  const _QuoteCard({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final ShippingOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7.r),
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: AppColors.paper,
          borderRadius: BorderRadius.circular(7.r),
          border: Border.all(
            color: selected ? AppColors.ink : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 20.w,
              color: AppColors.ink,
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  SizedBox(height: 3.h),
                  Text(
                    'checkout.deliveryDays'.trParams({
                      'min': '${option.minDays}',
                      'max': '${option.maxDays}',
                    }),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            MoneyText(Money.usd(option.priceMinor)),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.subtotalMinor,
    required this.shippingMinor,
  });

  final int subtotalMinor;
  final int? shippingMinor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 15.h),
      child: Column(
        children: [
          _row(
            context,
            'checkout.subtotal'.tr,
            MoneyText(Money.usd(subtotalMinor)),
          ),
          SizedBox(height: 8.h),
          _row(
            context,
            'checkout.shipping'.tr,
            shippingMinor == null
                ? Text(
                    '—',
                    style: Theme.of(context).textTheme.bodyMedium,
                  )
                : MoneyText(Money.usd(shippingMinor!)),
          ),
          Divider(height: 20.h),
          _row(
            context,
            'checkout.total'.tr,
            MoneyText(
              Money.usd(subtotalMinor + (shippingMinor ?? 0)),
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            bold: true,
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    Widget value, {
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
        value,
      ],
    );
  }
}
