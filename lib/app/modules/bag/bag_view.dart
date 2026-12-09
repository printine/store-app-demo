import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../core/models/money.dart';
import '../../core/services/cart_service.dart';
import '../../data/models/cart_line.dart';
import '../../data/models/product_summary.dart';
import '../../routes/app_routes.dart';
import '../../shared/app_assets.dart';
import '../../shared/widgets/commerce/money_text.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_icon.dart';
import '../../shared/widgets/foundation/app_image.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../theme/app_colors.dart';
import '../shell/shell_controller.dart';
import '../customization/pod_editor.dart';
import '../customization/pod_preview_image.dart';
import '../checkout/payment_widgets.dart';

class BagView extends StatefulWidget {
  const BagView({super.key});
  @override
  State<BagView> createState() => _BagViewState();
}

class _BagViewState extends State<BagView> {
  late final CartService cart;
  @override
  void initState() {
    super.initState();
    cart = Get.find<CartService>();
    cart.loadForBag();
  }

  void shop() => Get.find<ShellController>().selectTab(ShellController.shopTab);
  @override
  Widget build(BuildContext context) => Obx(() => ListView(
          key: const PageStorageKey('bag-scroll'),
          padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
          children: [
            const PendingPaymentBanner(),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                  child: Text('bag.title'.tr,
                      style: uiChinese
                          ? TextStyle(
                              fontSize: 28.sp, fontWeight: FontWeight.w500)
                          : uiSerif(31, height: 1)
                              .copyWith(letterSpacing: -.9))),
              Text(
                  '${cart.itemCount.value} ${ui(cart.itemCount.value == 1 ? 'item' : 'items', '件商品')}',
                  style: TextStyle(
                      fontSize: 13.sp, color: const Color(0xFF958A79)))
            ]),
            SizedBox(height: 20.h),
            if (cart.isSyncing.value && cart.isEmpty)
              const AppLoadingState()
            else if (cart.error.value != null && cart.isEmpty)
              AppErrorState(
                  title: 'error.title'.tr,
                  error: cart.error.value,
                  onRetry: cart.loadForBag)
            else if (cart.lines.isEmpty)
              Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: 5.w, vertical: 60.h),
                  child: Column(children: [
                    AppIcon(AppAssets.iconAsterisk,
                        size: 50.w, color: const Color(0xFFB0A28B)),
                    SizedBox(height: 20.h),
                    Text('bag.emptyTitle'.tr,
                        textAlign: TextAlign.center, style: uiSerif(30)),
                    SizedBox(height: 12.h),
                    Text('bag.emptyBody'.tr,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium),
                    SizedBox(height: 18.h),
                    AppButton(
                        label: 'home.cta'.tr,
                        expand: true,
                        onPressed: shop,
                        trailing: AppIcon(AppAssets.iconUpRight,
                            size: 16.w, color: AppColors.paper))
                  ]))
            else ...[
              for (final line in cart.lines)
                Padding(
                    padding: EdgeInsets.only(bottom: 20.h),
                    child: _BagLine(
                        line: line,
                        product: cart.productFor(line),
                        variant: cart.variantFor(line),
                        busy: cart.isMutating.value,
                        designUnavailable: cart.guestDesignsUnavailable.value,
                        onQuantity: (quantity) =>
                            cart.setQuantity(line, quantity),
                        onRemove: () => cart.remove(line))),
              if (cart.persistFailed.value)
                _Notice(
                    message: 'bag.savedLocallyFailed'.tr,
                    color: AppColors.error),
              if (cart.guestDesignsUnavailable.value)
                _Notice(
                    message: ui(
                        'Some saved guest designs have expired or could not be restored. Customize them again or remove them to continue.',
                        '部分游客设计已过期或暂时无法恢复，请重新定制或移除后继续。'),
                    color: AppColors.error,
                    actionLabel: 'common.tryAgain'.tr,
                    onAction: cart.loadForBag),
              if (cart.hasPendingMerge)
                _Notice(
                    message: 'bag.mergePending'.tr,
                    color: AppColors.error,
                    actionLabel: 'common.tryAgain'.tr,
                    onAction: cart.loadForBag),
              if (cart.error.value != null)
                _Notice(
                    message: 'bag.syncFailed'.tr,
                    color: AppColors.error,
                    actionLabel: 'common.tryAgain'.tr,
                    onAction: cart.loadForBag),
              Container(
                  padding: EdgeInsets.all(14.w),
                  decoration: BoxDecoration(
                      color: const Color(0xFFF6F3EC),
                      borderRadius: BorderRadius.circular(6.r)),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppIcon(AppAssets.iconCheck,
                            size: 16.w, color: const Color(0xFF847254)),
                        SizedBox(width: 9.w),
                        Expanded(
                            child: Text(
                                ui('A little thought goes a long way. Your design is saved with each item.',
                                    '一点心意，就很特别。每件商品都会保留对应的设计。'),
                                style: TextStyle(
                                    fontSize: 13.sp,
                                    height: 1.6,
                                    color: const Color(0xFF8B7E67))))
                      ])),
              SizedBox(height: 18.h),
              _summary(context, 'bag.subtotal'.tr, cart.subtotalMinor),
              _summary(context, 'checkout.shipping'.tr, null, delivery: true),
              SizedBox(height: 8.h),
              const Divider(),
              SizedBox(height: 10.h),
              _summary(context, 'bag.subtotal'.tr, cart.subtotalMinor,
                  bold: true),
              SizedBox(height: 19.h),
              AppButton(
                  label: 'bag.checkout'.tr,
                  expand: true,
                  onPressed: cart.subtotalMinor == null ||
                          cart.hasPendingMerge ||
                          cart.checkingGuestDesigns.value ||
                          cart.guestDesignsUnavailable.value
                      ? null
                      : () => Get.toNamed(AppRoutes.checkout)),
              UiV1Link(label: 'bag.continue'.tr, center: true, onTap: shop),
            ],
          ]));
  Widget _summary(BuildContext context, String label, int? amount,
          {bool delivery = false, bool bold = false}) =>
      Padding(
          padding: EdgeInsets.symmetric(vertical: 7.h),
          child: Row(children: [
            Expanded(
                child: Text(label,
                    style: TextStyle(
                        fontSize: (bold ? 18 : 14).sp,
                        color: AppColors.mutedText,
                        fontWeight: bold ? FontWeight.w600 : FontWeight.w400))),
            Text(
                delivery
                    ? ui('Calculated at checkout', '结算时计算')
                    : amount == null
                        ? 'product.priceUnavailable'.tr
                        : Money.usd(amount).format(),
                style: TextStyle(
                    fontSize: (bold ? 18 : 14).sp,
                    color: AppColors.ink,
                    fontWeight: bold ? FontWeight.w600 : FontWeight.w400))
          ]));
}

class _BagLine extends StatelessWidget {
  const _BagLine(
      {required this.line,
      required this.product,
      required this.variant,
      required this.busy,
      required this.designUnavailable,
      required this.onQuantity,
      required this.onRemove});
  final CartLine line;
  final ProductSummary? product;
  final ProductVariantSummary? variant;
  final bool busy;
  final bool designUnavailable;
  final ValueChanged<int> onQuantity;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) => Container(
      padding: EdgeInsets.only(bottom: 20.h),
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
            borderRadius: BorderRadius.circular(6.r),
            child: SizedBox(
                width: 94.w,
                height: 112.w,
                child: line.hasDesign
                    ? PodPreviewImage(
                        previewUrl: line.previewUrl,
                        fallbackUrl: product?.imageUrl,
                        title: product?.title ?? 'common.unavailable'.tr)
                    : AppImage(
                        url: product?.imageUrl,
                        semanticLabel:
                            product?.title ?? 'common.unavailable'.tr,
                        fit: BoxFit.contain))),
        SizedBox(width: 13.w),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(product?.mode.labelKey.tr ?? '',
              style: TextStyle(
                  fontSize: 11.sp,
                  letterSpacing: 1,
                  color: const Color(0xFF9A8160))),
          SizedBox(height: 5.h),
          Text(product?.title ?? 'common.unavailable'.tr,
              style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w500)),
          SizedBox(height: 4.h),
          Text(variant?.title ?? 'bag.unavailableLine'.tr,
              style:
                  TextStyle(fontSize: 12.sp, color: const Color(0xFF938977))),
          if (line.hasDesign)
            UiV1Link(
                label: line.personalizationMode == 'full_custom' &&
                        !designUnavailable
                    ? ui('Edit design', '编辑设计')
                    : ui('Customize again', '重新定制'),
                onTap: busy || product == null
                    ? null
                    : () async {
                        if (line.personalizationMode == 'full_custom' &&
                            !designUnavailable) {
                          final saved = await Get.to<bool>(() => PodEditorPage(
                              product: product!,
                              variantId: line.variantId,
                              quantity: line.quantity,
                              draftId: line.designSessionId));
                          if (saved == true)
                            await Get.find<CartService>().loadForBag();
                        } else {
                          Get.toNamed(AppRoutes.productFor(line.productId));
                        }
                      }),
          SizedBox(height: 10.h),
          Row(children: [
            Container(
                decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFE6E0D5)),
                    borderRadius: BorderRadius.circular(4.r)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  _QuantityButton(
                      icon: Icons.remove,
                      enabled: !busy &&
                          product != null &&
                          variant != null &&
                          line.quantity > 1,
                      onPressed: () => onQuantity(line.quantity - 1)),
                  Padding(
                      padding: EdgeInsets.symmetric(horizontal: 5.w),
                      child: Text('${line.quantity}',
                          style: TextStyle(fontSize: 13.sp))),
                  _QuantityButton(
                      icon: Icons.add,
                      enabled: !busy &&
                          product != null &&
                          variant != null &&
                          line.quantity < 99,
                      onPressed: () => onQuantity(line.quantity + 1))
                ])),
            const Spacer(),
            if (variant != null)
              MoneyText(Money.usd(variant!.priceCents * line.quantity),
                  style:
                      TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w500))
          ]),
          TextButton(
              onPressed: busy ? null : onRemove,
              style: TextButton.styleFrom(
                  padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
              child: Text('bag.remove'.tr,
                  style: TextStyle(
                      fontSize: 12.sp,
                      color: AppColors.mutedText,
                      decoration: TextDecoration.underline))),
        ])),
      ]));
}

class _QuantityButton extends StatelessWidget {
  const _QuantityButton(
      {required this.icon, required this.enabled, required this.onPressed});
  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
      width: 26.w,
      height: 28.w,
      child: IconButton(
          onPressed: enabled ? onPressed : null,
          padding: EdgeInsets.zero,
          icon: Icon(icon, size: 13.w),
          constraints: const BoxConstraints()));
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.message,
    required this.color,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final Color color;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: color,
                  ),
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}
