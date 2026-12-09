import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../../core/models/money.dart';
import '../../../data/models/product_summary.dart';
import '../../../theme/app_colors.dart';
import '../../../shared/app_assets.dart';
import '../foundation/app_icon.dart';
import '../foundation/app_image.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.onTap});
  final ProductSummary product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final minor = product.minimumPriceMinor;
    return Semantics(
        button: true,
        label: product.title,
        child: Material(
            color: AppColors.paper,
            child: InkWell(
                onTap: onTap,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                          borderRadius: BorderRadius.circular(7.r),
                          child: AspectRatio(
                              aspectRatio: 1,
                              child: Stack(fit: StackFit.expand, children: [
                                AppImage(
                                    url: product.imageUrl,
                                    semanticLabel: product.title,
                                    fit: BoxFit.cover,
                                    fallbackBackground:
                                        const Color(0xFFE9E5DC),
                                    loading: AppImageLoading.steady,
                                    showPlaceholderIcon: false),
                                Positioned(
                                    top: 9.w,
                                    left: 9.w,
                                    right: 9.w,
                                    child: Align(
                                        alignment: Alignment.topLeft,
                                        child: Container(
                                            padding: EdgeInsets.symmetric(
                                                horizontal: 5.w, vertical: 3.w),
                                            decoration: BoxDecoration(
                                                color: const Color(0x99000000),
                                                borderRadius:
                                                    BorderRadius.circular(3.r)),
                                            child: Text(
                                                product.mode.labelKey.tr,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                    fontSize: 11.sp,
                                                    letterSpacing: .1,
                                                    color: Colors.white))))),
                              ]))),
                      SizedBox(height: 8.h),
                      ConstrainedBox(
                          constraints: BoxConstraints(
                              minHeight: MediaQuery.textScalerOf(context)
                                      .scale(14.sp) *
                                  1.5 *
                                  2),
                          child: Text(product.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 14.sp,
                                  height: 1.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.ink))),
                      SizedBox(height: 5.h),
                      Row(children: [
                        Expanded(
                            child: Text(
                                '${product.hasVaryingPrices ? '${'product.from'.tr} ' : ''}${minor == null ? 'product.priceUnavailable'.tr : Money.usd(minor).format()}',
                                style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink))),
                        AppIcon(AppAssets.iconUpRight, size: 13.w)
                      ]),
                    ]))));
  }
}
