import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../data/models/product_summary.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_flow_heading.dart';
import '../../shared/widgets/foundation/app_image.dart';
import '../../shared/widgets/foundation/app_page.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../theme/app_colors.dart';
import '../information/information_view.dart';
import 'product_controller.dart';

class ProductInformationView extends StatelessWidget {
  const ProductInformationView({super.key, required this.page});
  final String page;
  @override
  Widget build(BuildContext context) {
    final product = Get.arguments is ProductSummary
        ? Get.arguments as ProductSummary
        : Get.isRegistered<ProductController>()
            ? Get.find<ProductController>().product.value
            : null;
    final size = page == 'productSize';
    return AppPage(
        topBar: AppTopBar(
            title: size
                ? ui('Size & fit', '尺寸与规格')
                : ui('Product details', '商品信息'),
            showBack: true),
        child: ListView(
            padding: EdgeInsets.fromLTRB(20.w, 23.h, 20.w, 28.h),
            children: [
              AppFlowHeading(
                  eyebrow:
                      size ? 'THE LITTLE MEASUREMENTS' : 'THOUGHTFULLY MADE',
                  title: size
                      ? ui('Find your fit.', '选一个合适的规格。')
                      : ui('Made for the everyday.', '用心，做好日常。')),
              SizedBox(
                  height: (size ? 190 : 210).w,
                  child: AppImage(
                      url: product?.imageUrl,
                      semanticLabel: product?.title ?? '',
                      fit: BoxFit.contain)),
              SizedBox(height: 23.h),
              if (product != null)
                Text(product.title,
                    style: Theme.of(context).textTheme.titleMedium),
              SizedBox(height: 12.h),
              if (!size) ...[
                Text(
                    ui('A simple everyday favorite, with a little room for your own personality.',
                        '简约的日常好物，留一点空间，装下你的个性。'),
                    style: Theme.of(context).textTheme.bodyMedium),
                UiV1Row(
                    title: ui('Size & specifications', '尺寸与规格'),
                    onTap: () => Get.toNamed('/information/productSize',
                        arguments: product)),
                UiV1Row(
                    title: ui('Delivery & returns', '配送与退换'),
                    onTap: () => openUiPage('productShipping')),
              ] else ...[
                Text(ui('Available specification', '可选规格'),
                    style: Theme.of(context).textTheme.titleMedium),
                SizedBox(height: 12.h),
                if (product != null)
                  Wrap(spacing: 8.w, runSpacing: 8.h, children: [
                    for (final variant in product.variants)
                      OutlinedButton(
                          onPressed: () {
                            if (Get.isRegistered<ProductController>())
                              Get.find<ProductController>()
                                  .selectVariant(variant.id);
                            Get.back();
                          },
                          style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(5.r))),
                          child: Text(variant.title,
                              style: TextStyle(
                                  fontSize: 16.sp, color: AppColors.ink)))
                  ]),
                SizedBox(height: 12.h),
                Text(
                    ui('Select the actual store SKU on the product page.',
                        '请在商品页选择实际可售 SKU。'),
                    style: Theme.of(context).textTheme.bodyMedium),
                SizedBox(height: 18.h),
                AppButton(
                    label: ui('Back to product', '返回商品'),
                    expand: true,
                    onPressed: () => Get.back()),
              ],
            ]));
  }
}
