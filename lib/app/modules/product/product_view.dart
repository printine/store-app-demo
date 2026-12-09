import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../core/models/load_phase.dart';
import '../../core/models/money.dart';
import '../../data/models/product_summary.dart';
import '../../shared/app_assets.dart';
import '../../shared/widgets/commerce/money_text.dart';
import '../../shared/widgets/commerce/bag_shortcut.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_notice.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../customization/pod_editor.dart';
import '../customization/easy_preview_dock.dart';
import '../shell/shell_controller.dart';
import 'product_content.dart';
import 'product_controller.dart';
import 'product_gallery.dart';
import 'product_options.dart';
import 'product_skeleton.dart';

class ProductView extends StatelessWidget {
  const ProductView({super.key});
  Future<void> _design(ProductController controller) async {
    final product = controller.product.value;
    final variant = controller.selectedVariant;
    if (product == null || variant == null) return;
    final saved = await Get.to<bool>(() => PodEditorPage(
        product: product,
        variantId: variant.id,
        quantity: controller.quantity.value));
    if (saved == true) AppNotice.success('bag.added'.tr);
  }

  Future<void> _add(ProductController controller) async {
    final added = await controller.addToBag();
    if (added) {
      AppNotice.success('bag.added'.tr);
    } else if (controller.product.value?.mode != ProductMode.easyCustomize)
      AppNotice.error('bag.syncFailed'.tr);
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<ProductController>();
    return Obx(() => AppPage(
          topBar: AppTopBar(
              title: ui('Personalize', '商品详情'),
              showBack: true,
              actions: [
                Obx(() => BagShortcut(
                    key: const ValueKey('product-bag-shortcut'),
                    count: Get.find<ShellController>().bagCount.value,
                    onPressed: () {
                      Get.find<ShellController>()
                          .selectTab(ShellController.bagTab);
                      Get.until((route) => route.isFirst);
                    })),
              ]),
          bottomAction: controller.phase.value == LoadPhase.loading
              ? const ProductDetailBottomSkeleton()
              : controller.product.value == null
                  ? null
                  : Row(children: [
                      Container(
                          decoration: BoxDecoration(
                              border:
                                  Border.all(color: const Color(0xFFDED9CF)),
                              borderRadius: BorderRadius.circular(6.r)),
                          child: Obx(() =>
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(
                                    onPressed: controller.quantity.value > 1
                                        ? () => controller.setQuantity(
                                            controller.quantity.value - 1)
                                        : null,
                                    icon: const Icon(Icons.remove),
                                    iconSize: 16.w),
                                Text('${controller.quantity.value}',
                                    style: TextStyle(fontSize: 16.sp)),
                                IconButton(
                                    onPressed: controller.quantity.value < 99
                                        ? () => controller.setQuantity(
                                            controller.quantity.value + 1)
                                        : null,
                                    icon: const Icon(Icons.add),
                                    iconSize: 16.w)
                              ]))),
                      SizedBox(width: 11.w),
                      Expanded(
                          child: controller.product.value!.mode ==
                                  ProductMode.easyCustomize
                              ? FilledButton(
                                  onPressed: !controller.canAdd ||
                                          controller.isAdding.value
                                      ? null
                                      : () => _add(controller),
                                  style: FilledButton.styleFrom(
                                      minimumSize: Size(double.infinity, 48.h),
                                      shape: const StadiumBorder()),
                                  child: controller.isAdding.value
                                      ? SizedBox(
                                          width: 18.w,
                                          height: 18.w,
                                          child: const CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white))
                                      : Text('product.addToCart'.tr,
                                          style: TextStyle(
                                              fontSize: 14.sp,
                                              fontWeight: FontWeight.w600)))
                              : AppButton(
                                  label: controller.product.value!.mode ==
                                          ProductMode.fullCustom
                                      ? ui('Customize', '定制')
                                      : 'product.addToCart'.tr,
                                  expand: true,
                                  busy: controller.isAdding.value,
                                  onPressed: controller.product.value!.mode ==
                                          ProductMode.fullCustom
                                      ? controller.selectedVariant == null
                                          ? null
                                          : () => _design(controller)
                                      : !controller.canAdd ||
                                              controller.isAdding.value
                                          ? null
                                          : () => _add(controller))),
                    ]),
          child: Obx(() {
            if (controller.phase.value == LoadPhase.loading)
              return const ProductDetailSkeleton();
            if (controller.phase.value == LoadPhase.error)
              return AppErrorState(
                  title: 'error.title'.tr,
                  error: controller.error.value,
                  onRetry: controller.load);
            final product = controller.product.value;
            if (product == null)
              return AppEmptyState(
                  illustration: AppAssets.illustrationUnavailable,
                  title: ui('Taking a little pause.', '这件好物，暂时休息一下。'),
                  message: ui(
                      'This product or its approved source is no longer available. Your other designs are safe.',
                      '该商品或已批准的来源暂不可用，其他设计不受影响。'),
                  actions: [
                    AppButton(
                        label: ui('Explore other products', '查看其他商品'),
                        onPressed: () => Get.back())
                  ]);
            final price = controller.selectedVariant == null
                ? null
                : Money.usd(controller.selectedVariant!.priceCents);
            final detail = controller.details!;
            final summary = Padding(
                padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 16.h),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (product.mode == ProductMode.easyCustomize) ...[
                        Text(
                            ui('PRINTINE · DESIGNER COLLECTION',
                                'PRINTINE · 设计师精选'),
                            style: TextStyle(
                                fontSize: 10.sp,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.3)),
                        SizedBox(height: 10.h),
                      ],
                      Text(product.title,
                          style: uiChinese
                              ? TextStyle(
                                  fontSize: 20.sp,
                                  fontWeight: FontWeight.w500,
                                  height: 1.3)
                              : uiSerif(
                                      product.mode == ProductMode.easyCustomize
                                          ? 28
                                          : 22,
                                      height: 1.15)
                                  .copyWith(letterSpacing: -.4)),
                      if (price != null) ...[
                        SizedBox(height: 8.h),
                        MoneyText(price,
                            style: TextStyle(
                                fontSize:
                                    product.mode == ProductMode.easyCustomize
                                        ? 21.sp
                                        : 17.sp,
                                fontWeight:
                                    product.mode == ProductMode.easyCustomize
                                        ? FontWeight.w600
                                        : FontWeight.w500)),
                      ],
                    ]));
            if (product.mode == ProductMode.easyCustomize) {
              return ColoredBox(
                  color: const Color(0xFFFAF8F4),
                  child: DefaultTextStyle.merge(
                      style: const TextStyle(color: Color(0xFF181818)),
                      child: ListView(padding: EdgeInsets.zero, children: [
                        PodEditorSurface(
                            key: ValueKey(
                                'pod_${product.id}_${controller.selectedVariantId.value}'),
                            product: product,
                            variantId: controller.selectedVariantId.value!,
                            quantity: controller.quantity.value,
                            onSaveReady: controller.setCustomizationAction,
                            easyLayout: (preview, controls, edited, height) =>
                                EasyPreviewDock(
                                    previewBuilder: preview,
                                    previewHeight: height,
                                    edited: edited,
                                    beforeConfiguration: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          summary,
                                          if (detail.options.isNotEmpty)
                                            ProductOptions(
                                                controller: controller),
                                        ]),
                                    configuration: controls,
                                    afterConfiguration:
                                        ProductContent(product: detail))),
                      ])));
            }
            return ListView(padding: EdgeInsets.zero, children: [
              ProductGallery(key: ValueKey(product.id), product: detail),
              summary,
              ProductOptions(controller: controller),
              ProductContent(product: detail),
            ]);
          }),
        ));
  }
}
