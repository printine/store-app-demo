import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../core/models/load_phase.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/category_summary.dart';
import '../../data/models/product_summary.dart';
import '../../shared/widgets/commerce/product_card_skeleton.dart';
import '../../shared/widgets/foundation/app_skeleton_shimmer.dart';
import '../../shared/app_assets.dart';
import '../../shared/widgets/commerce/product_card.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_icon.dart';
import '../../shared/widgets/foundation/app_refresh_view.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../routes/app_routes.dart';
import '../../theme/app_colors.dart';
import '../shell/shell_controller.dart';
import '../shop/shop_controller.dart';
import '../shop/shop_filters.dart';
import 'home_controller.dart';
import 'home_category_skeleton.dart';

void _openShop([ShopFilters filters = const ShopFilters()]) {
  Get.find<ShopController>().applyFilters(filters);
  Get.find<ShellController>().selectTab(ShellController.shopTab);
}

class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  Future<IndicatorResult> _refresh() async {
    return await controller.refresh()
        ? IndicatorResult.success
        : IndicatorResult.fail;
  }

  @override
  Widget build(BuildContext context) {
    final home = controller;
    return AppRefreshView(
        onRefresh: _refresh,
        builder: (context, physics) => ListView(
                key: const PageStorageKey('home-scroll'),
                physics: physics,
                padding: EdgeInsets.zero,
                children: [
                  const _HeroCard(),
                  Container(
                      padding: EdgeInsets.all(11.w),
                      decoration: const BoxDecoration(
                          color: Color(0xFFFAF8F3),
                          border: Border(
                              bottom: BorderSide(color: AppColors.border))),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppIcon(AppAssets.iconCheck,
                                size: 12.w, color: const Color(0xFF6F8061)),
                            SizedBox(width: 7.w),
                            Flexible(
                                child: Text('home.benefit'.tr,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontSize: 12.sp,
                                        color: const Color(0xFF827A6B))))
                          ])),
                  Padding(
                      padding: EdgeInsets.fromLTRB(18.w, 22.h, 18.w, 22.h),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Heading(
                                eyebrow: 'home.categoriesEyebrow'.tr,
                                title: 'home.categoriesTitle'.tr),
                            SizedBox(height: 13.h),
                            Obx(() => _HomeSectionContent(
                                phase: home.categoryPhase.value,
                                error: home.categoryError.value,
                                onRetry: home.loadCategories,
                                retryKey:
                                    const ValueKey('home-categories-retry'),
                                loading: const HomeCategorySkeleton(
                                    key: ValueKey('home-categories-loading')),
                                empty: Text('home.emptyTitle'.tr),
                                child: SingleChildScrollView(
                                  key: const ValueKey('home-category-rail'),
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (final category in home.categories)
                                        Padding(
                                          padding: EdgeInsets.only(right: 12.w),
                                          child: _CategoryShortcut(
                                            key: ValueKey(
                                                'home-category-${category.id}'),
                                            width: 88.w *
                                                MediaQuery.textScalerOf(context)
                                                    .scale(1)
                                                    .clamp(1.0, 1.5),
                                            label: _categoryLabel(category),
                                            imageUrl: category.imageUrl,
                                            onTap: () => _openShop(ShopFilters(
                                                categoryId: category.id)),
                                          ),
                                        ),
                                    ],
                                  ),
                                ))),
                          ])),
                  Padding(
                      padding: EdgeInsets.fromLTRB(18.w, 0, 18.w, 22.h),
                      child: Column(children: [
                        _Heading(
                            eyebrow: 'home.freshEyebrow'.tr,
                            title: 'home.freshTitle'.tr,
                            onViewAll: _openShop),
                        SizedBox(height: 13.h),
                        Obx(() => _HomeSectionContent(
                            phase: home.productPhase.value,
                            error: home.productError.value,
                            onRetry: home.loadProducts,
                            retryKey: const ValueKey('home-products-retry'),
                            loading: const _HomeProductGrid(loading: true),
                            empty: Text('home.productsEmpty'.tr),
                            child: _HomeProductGrid(
                                products: home.products.toList()))),
                      ])),
                  Padding(
                      padding: EdgeInsets.fromLTRB(18.w, 0, 18.w, 22.h),
                      child: Material(
                          key: const ValueKey('home-ready-card'),
                          color: const Color(0xFFE6EADF),
                          borderRadius: BorderRadius.circular(7.r),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                              key: const ValueKey('home-shop-ready'),
                              onTap: _openShop,
                              child: Padding(
                                  padding: EdgeInsets.all(18.w),
                                  child: Row(children: [
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          Text('home.collectionTitle'.tr,
                                              style: uiSerif(22,
                                                  height: 1.05, italic: true)),
                                          SizedBox(height: 5.h),
                                          Text('home.collectionBody'.tr,
                                              style: TextStyle(
                                                  fontSize: 14.sp,
                                                  color:
                                                      const Color(0xFF7B876E)))
                                        ])),
                                    AppIcon(AppAssets.iconUpRight, size: 26.w)
                                  ]))))),
                ]));
  }
}

class _HomeSectionContent extends StatelessWidget {
  const _HomeSectionContent(
      {required this.phase,
      required this.loading,
      required this.empty,
      required this.child,
      required this.retryKey,
      required this.onRetry,
      this.error});
  final LoadPhase phase;
  final Widget loading, empty, child;
  final Key retryKey;
  final ApiException? error;
  final Future<bool> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    if (phase == LoadPhase.loading) return loading;
    final failure =
        _HomeSectionError(error: error, onRetry: onRetry, retryKey: retryKey);
    if (phase == LoadPhase.error) return failure;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      phase == LoadPhase.empty ? empty : child,
      if (error != null) ...[SizedBox(height: 8.h), failure],
    ]);
  }
}

class _HomeSectionError extends StatelessWidget {
  const _HomeSectionError(
      {required this.error, required this.onRetry, required this.retryKey});
  final ApiException? error;
  final Future<bool> Function() onRetry;
  final Key retryKey;

  @override
  Widget build(BuildContext context) {
    final message = Text(localizeApiFailure(error),
        style: TextStyle(fontSize: 13.sp, height: 1.5, color: AppColors.error));
    final retry = TextButton(
        key: retryKey, onPressed: onRetry, child: Text('common.retry'.tr));
    if (MediaQuery.textScalerOf(context).scale(1) > 1.35) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        message,
        Align(alignment: Alignment.centerRight, child: retry),
      ]);
    }
    return Row(
        children: [Expanded(child: message), SizedBox(width: 8.w), retry]);
  }
}

class _HomeProductGrid extends StatelessWidget {
  const _HomeProductGrid({this.products = const [], this.loading = false});
  final List<ProductSummary> products;
  final bool loading;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final large = MediaQuery.textScalerOf(context).scale(1) > 1.35;
        final width =
            large ? constraints.maxWidth : (constraints.maxWidth - 11.w) / 2;
        final cards = Wrap(spacing: 11.w, runSpacing: 17.h, children: [
          for (var index = 0; index < (loading ? 2 : products.length); index++)
            SizedBox(
                width: width,
                key: loading
                    ? ValueKey('home-product-skeleton-$index')
                    : ValueKey('home-product-${products[index].id}'),
                child: loading
                    ? const ProductCardSkeleton()
                    : ProductCard(
                        product: products[index],
                        onTap: () => Get.toNamed(
                            AppRoutes.productFor(products[index].id)))),
        ]);
        return loading
            ? Semantics(
                label: 'home.productsLoading'.tr,
                child: ExcludeSemantics(child: cards))
            : cards;
      });
}

class _HeroCard extends StatelessWidget {
  const _HeroCard();
  @override
  Widget build(BuildContext context) => Container(
      key: const ValueKey('home-hero'),
      decoration: const BoxDecoration(color: AppColors.oat),
      padding: EdgeInsets.fromLTRB(22.w, 22.h, 22.w, 0),
      clipBehavior: Clip.hardEdge,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          AppIcon(AppAssets.iconAsterisk, size: 15.w, color: AppColors.coral),
          SizedBox(width: 7.w),
          Expanded(
              child: Text('home.eyebrow'.tr,
                  style: TextStyle(
                      fontSize: 12.sp,
                      letterSpacing: 1.4,
                      color: const Color(0xFF726B5D))))
        ]),
        SizedBox(height: 13.h),
        ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 265.w),
            child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: ui('Everyday things.\n', '日常好物。\n')),
                  TextSpan(
                      text: ui('Entirely you.', '你的独一无二。'),
                      style: TextStyle(
                          color: const Color(0xFF84745D),
                          fontStyle:
                              uiChinese ? FontStyle.normal : FontStyle.italic))
                ]),
                style: uiChinese
                    ? TextStyle(
                        fontSize: 37.sp,
                        height: 1.13,
                        fontWeight: FontWeight.w500,
                        letterSpacing: -1.4,
                        color: AppColors.ink)
                    : uiSerif(44, height: 1.5).copyWith(letterSpacing: -1.6))),
        SizedBox(height: 12.h),
        ConstrainedBox(
            constraints: BoxConstraints(maxWidth: (uiChinese ? 190 : 210).w),
            child: Text('home.body'.tr,
                style: TextStyle(
                    fontSize: 14.sp,
                    height: 1.7,
                    color: const Color(0xFF766D5D)))),
        SizedBox(height: 15.h),
        AppButton(
            key: const ValueKey('home-explore'),
            label: 'home.cta'.tr,
            compact: true,
            onPressed: _openShop,
            trailing: AppIcon(AppAssets.iconUpRight,
                size: 16.w, color: AppColors.paper)),
        SizedBox(
            height: 146.w,
            child: ExcludeSemantics(
                child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                  right: -19.w,
                  top: -64.w,
                  width: 222.w,
                  height: 239.w,
                  child: Transform.rotate(
                      angle: -.157,
                      child: SvgPicture.asset('assets/ui_v1/tote.svg'))),
              Positioned(
                  left: 5.w,
                  bottom: 0,
                  width: 130.w,
                  height: 145.w,
                  child: Transform.rotate(
                      angle: .157,
                      child: SvgPicture.asset('assets/ui_v1/mug.svg'))),
              Positioned(
                  left: 121.w,
                  top: 36.w,
                  child: Transform.rotate(
                      angle: -.209,
                      child: Container(
                          width: 78.w,
                          height: 78.w,
                          decoration: const BoxDecoration(
                              color: AppColors.coral, shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: Text('Your idea\nlooks good\non you!',
                              textAlign: TextAlign.center,
                              style: uiSerif(14,
                                  height: 1.05,
                                  italic: true,
                                  color: const Color(0xFFFFF8EB)))))),
              Positioned(
                  right: 0,
                  bottom: 12.h,
                  child: Text('ONE OF A KIND. LIKE YOU.',
                      style: TextStyle(
                          fontSize: 10.sp,
                          letterSpacing: 1.5,
                          color: const Color(0xFF8E816A)))),
            ]))),
      ]));
}

class _Heading extends StatelessWidget {
  const _Heading({required this.eyebrow, required this.title, this.onViewAll});
  final String eyebrow, title;
  final VoidCallback? onViewAll;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(eyebrow,
              style: TextStyle(
                  fontSize: 12.sp,
                  letterSpacing: 1.2,
                  color: const Color(0xFF948875))),
          SizedBox(height: 5.h),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                  child: Text(title,
                      style: uiChinese
                          ? TextStyle(
                              fontSize: 21.sp, fontWeight: FontWeight.w500)
                          : uiSerif(23, height: 1.15)
                              .copyWith(letterSpacing: -.5))),
              if (onViewAll != null) ...[
                SizedBox(width: 8.w),
                TextButton(
                  key: const ValueKey('home-view-all-products'),
                  onPressed: onViewAll,
                  style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(48, 36)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('home.viewAll'.tr, style: TextStyle(fontSize: 14.sp)),
                    SizedBox(width: 4.w),
                    AppIcon(AppAssets.iconUpRight, size: 13.w),
                  ]),
                ),
              ],
            ],
          ),
        ],
      );
}

class _CategoryShortcut extends StatelessWidget {
  const _CategoryShortcut({
    super.key,
    required this.width,
    required this.label,
    required this.onTap,
    this.imageUrl,
  });

  final double width;
  final String label;
  final VoidCallback onTap;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final initial = label.trim().isEmpty ? '' : label.trim().characters.first;
    final fallback = Center(
      child: Text(
        initial,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: AppColors.mutedText,
              fontSize: 22.sp,
            ),
      ),
    );
    return SizedBox(
      width: width,
      child: Material(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(12.r),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 4.h),
            child: Column(
              children: [
                Container(
                  width: width,
                  height: width,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppColors.softBackdrop,
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                  child: imageUrl == null || imageUrl!.isEmpty
                      ? fallback
                      : Image.network(
                          imageUrl!,
                          fit: BoxFit.cover,
                          semanticLabel: label,
                          loadingBuilder: (_, child, progress) => progress ==
                                  null
                              ? child
                              : const AppSkeletonShimmer(
                                  child: ColoredBox(color: Color(0xFFE9E5DC))),
                          errorBuilder: (_, __, ___) => fallback,
                        ),
                ),
                SizedBox(height: 9.h),
                SizedBox(
                  height:
                      MediaQuery.textScalerOf(context).scale(14.sp) * 1.4 * 2,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontSize: 14.sp,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: AppColors.ink,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _categoryLabel(CategorySummary category) {
  final key = switch (category.slug) {
    'apparel' => 'category.apparel',
    't-shirts' => 'category.tShirts',
    'hoodies' => 'category.hoodies',
    'mugs' => 'category.mugs',
    'bags' => 'category.bags',
    'gifts' => 'category.gifts',
    'phone-cases' => 'category.phoneCases',
    _ => null,
  };
  return key == null ? category.name : key.tr;
}
