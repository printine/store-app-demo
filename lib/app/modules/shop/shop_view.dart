import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../data/models/product_summary.dart';
import '../../routes/app_routes.dart';
import '../../shared/app_assets.dart';
import '../../shared/widgets/commerce/product_card.dart';
import '../../shared/widgets/foundation/app_button.dart';
import '../../shared/widgets/foundation/app_icon.dart';
import '../../shared/widgets/foundation/app_refresh_view.dart';
import '../../shared/widgets/foundation/app_states.dart';
import '../../theme/app_colors.dart';
import 'shop_controller.dart';
import 'shop_filter_sheet.dart';
import 'shop_filters.dart';
import '../../shared/widgets/commerce/product_card_skeleton.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';

class ShopView extends GetView<ShopController> {
  const ShopView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final hasLoaded = controller.hasLoaded.value;
      final initialError = controller.initialError.value;
      final products = controller.products.toList();
      final initialLoading = controller.isInitialLoading.value && !hasLoaded;

      if (!hasLoaded && !initialLoading && initialError != null) {
        return ListView(
          padding: EdgeInsets.symmetric(horizontal: 18.w),
          children: [
            AppErrorState(
              title: 'shop.loadErrorTitle'.tr,
              error: initialError,
              onRetry: controller.loadInitial,
            ),
          ],
        );
      }

      return AppRefreshView(
        key: ValueKey('shop-refresh-${controller.queryRevision.value}'),
        onRefresh: () async => await controller.refresh()
            ? IndicatorResult.success
            : IndicatorResult.fail,
        onLoad: hasLoaded
            ? () async {
                if (!controller.hasMore.value) return IndicatorResult.noMore;
                final loaded = await controller.loadMore();
                if (!loaded) return IndicatorResult.fail;
                return controller.hasMore.value
                    ? IndicatorResult.success
                    : IndicatorResult.noMore;
              }
            : null,
        builder: (context, physics) => CustomScrollView(
          key: PageStorageKey('shop-scroll-${controller.queryRevision.value}'),
          physics: physics,
          slivers: [
            SliverToBoxAdapter(
                child: _ShopControls(controller: controller, compact: false)),
            if (controller.refreshError.value != null)
              SliverToBoxAdapter(
                  child: Padding(
                      padding: EdgeInsets.all(18.w),
                      child: _RefreshFailureNotice(
                          failure: controller.refreshError.value!,
                          onRetry: controller.refresh))),
            if (controller.catalogError.value != null)
              SliverToBoxAdapter(
                  child: Padding(
                      padding: EdgeInsets.all(18.w),
                      child: _RefreshFailureNotice(
                          failure: controller.catalogError.value!,
                          onRetry: controller.refresh,
                          titleKey: 'shop.filtersLoadFailed'))),
            if (products.isEmpty && !initialLoading)
              SliverToBoxAdapter(
                  child: Padding(
                      padding: EdgeInsets.symmetric(
                          horizontal: 23.w, vertical: 60.h),
                      child: Column(children: [
                        AppIcon(AppAssets.iconAsterisk,
                            size: 50.w, color: const Color(0xFFB0A28B)),
                        SizedBox(height: 14.h),
                        Text(ui('Nothing here just yet.', '这里暂时还没有商品。'),
                            textAlign: TextAlign.center, style: uiSerif(30)),
                        SizedBox(height: 10.h),
                        Text(ui('Try a different category.', '试试其他分类吧。'),
                            style: Theme.of(context).textTheme.bodyMedium),
                        SizedBox(height: 18.h),
                        AppButton(
                            label: 'shop.clearFilters'.tr,
                            onPressed: controller.clearFilters),
                      ])))
            else
              SliverPadding(
                  padding: EdgeInsets.fromLTRB(18.w, 0, 18.w, 22.h),
                  sliver: _ProductSliver(
                      products: products, loading: initialLoading)),
            if (controller.loadMoreError.value != null)
              SliverToBoxAdapter(
                  child: Padding(
                      padding: EdgeInsets.all(18.w),
                      child: _RefreshFailureNotice(
                          failure: controller.loadMoreError.value!,
                          titleKey: 'shop.loadMoreFailed',
                          onRetry: controller.loadMore))),
          ],
        ),
      );
    });
  }
}

class _ShopControls extends StatelessWidget {
  const _ShopControls({required this.controller, required this.compact});

  final ShopController controller;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final filters = controller.filters.value;
    final catalog = controller.catalog.value;
    return Column(
      key: const ValueKey('shop-fixed-controls'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
            padding: EdgeInsets.fromLTRB(18.w, 18.h, 18.w, 10.h),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('LITTLE THINGS. BIG PERSONALITY.',
                  style: TextStyle(
                      fontSize: 12.sp,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w500,
                      color: AppColors.mutedText)),
              SizedBox(height: 6.h),
              Text('shop.title'.tr,
                  key: const ValueKey('shop-heading'),
                  style: uiChinese
                      ? TextStyle(
                          fontSize: 28.sp,
                          fontWeight: FontWeight.w500,
                          color: AppColors.ink)
                      : uiSerif(32, height: 1.1)),
              SizedBox(height: 7.h),
              Text('shop.description'.tr,
                  style: TextStyle(
                      fontSize: 14.sp, color: const Color(0xFF8D8375))),
            ])),
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.fromLTRB(18.w, 0, 18.w, 11.h),
            child: Row(children: [
              _CategoryChip(
                  key: const ValueKey('shop-category-all'),
                  label: 'shop.allCategories'.tr,
                  selected: filters.categoryId == null,
                  onTap: () => controller.selectCategory(null)),
              for (final category in catalog.categories) ...[
                SizedBox(width: 7.w),
                _CategoryChip(
                    key: ValueKey('shop-category-${category.id}'),
                    label: category.name,
                    selected: filters.categoryId == category.id,
                    onTap: () => controller.selectCategory(category.id))
              ],
            ])),
        Container(
            margin: EdgeInsets.only(bottom: 17.h),
            padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 8.h),
            decoration: const BoxDecoration(
                border: Border.symmetric(
                    horizontal: BorderSide(color: Color(0xFFF1EEE8)))),
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const ValueKey('shop-open-filters'),
                onPressed: () => _showFilters(context),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  AppIcon(AppAssets.iconSliders, size: 18.w),
                  SizedBox(width: 8.w),
                  Flexible(
                      child: Text('shop.filters'.tr,
                          style: TextStyle(
                              fontSize: 14.sp, color: AppColors.ink))),
                ]),
              ),
            )),
      ],
    );
  }

  Future<void> _showFilters(BuildContext context) async {
    final result = await showModalBottomSheet<ShopFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
      ),
      builder: (_) => ShopFilterSheet(
        initialFilters: controller.filters.value,
      ),
    );
    if (result != null && !controller.isClosed) controller.applyFilters(result);
  }
}

/// Build only visible rows, while allowing price lines to grow at large text sizes.
class _ProductSliver extends StatelessWidget {
  const _ProductSliver({required this.products, this.loading = false});
  final List<ProductSummary> products;
  final bool loading;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          final columns = textScale > 1.35
              ? 1
              : constraints.crossAxisExtent >= 700
                  ? 3
                  : 2;
          final count = loading ? 6 : products.length;
          final rows = (count + columns - 1) ~/ columns;
          return SliverList(
              delegate: SliverChildBuilderDelegate((context, row) {
            final content = Padding(
              padding: EdgeInsets.only(bottom: row == rows - 1 ? 0 : 17.h),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (var column = 0; column < columns; column++) ...[
                  if (column > 0) SizedBox(width: 11.w),
                  Expanded(
                      child: row * columns + column >= count
                          ? const SizedBox.shrink()
                          : loading
                              ? const ProductCardSkeleton()
                              : ProductCard(
                                  product: products[row * columns + column],
                                  onTap: () => Get.toNamed(AppRoutes.productFor(
                                      products[row * columns + column].id)))),
                ],
              ]),
            );
            return loading
                ? Semantics(
                    label: row == 0 ? 'shop.initialLoading'.tr : null,
                    child: ExcludeSemantics(child: content))
                : content;
          }, childCount: rows));
        },
      );
}

class _RefreshFailureNotice extends StatelessWidget {
  const _RefreshFailureNotice({
    required this.failure,
    required this.onRetry,
    this.titleKey = 'shop.refreshFailed',
  });

  final ApiException failure;
  final Future<bool> Function() onRetry;
  final String titleKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: AppColors.errorBackground,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: AppColors.coral.withOpacity(0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titleKey.tr,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.error,
                        fontSize: 13.sp,
                      ),
                ),
                SizedBox(height: 3.h),
                Text(
                  localizeApiFailure(failure),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          TextButton(
            onPressed: onRetry,
            child: Text(
              'shop.retryRefresh'.tr,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
      color: selected ? AppColors.ink : AppColors.paper,
      shape: StadiumBorder(
          side: BorderSide(
              color: selected ? AppColors.ink : const Color(0xFFE6E1D8))),
      child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
              child: Text(label,
                  style: TextStyle(
                      fontSize: 13.sp,
                      color: selected
                          ? AppColors.paper
                          : const Color(0xFF827967))))));
}
