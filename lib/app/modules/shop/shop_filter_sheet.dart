import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../data/models/product_summary.dart';
import '../../shared/widgets/foundation/filter_sheet_button.dart';
import '../../shared/widgets/foundation/filter_sheet_form_field.dart';
import '../../theme/app_colors.dart';
import '../../theme/filter_sheet_theme.dart';
import 'shop_filters.dart';
import 'widgets/shop_filter_chip.dart';

class ShopFilterSheet extends StatefulWidget {
  const ShopFilterSheet({
    super.key,
    required this.initialFilters,
  });

  final ShopFilters initialFilters;

  @override
  State<ShopFilterSheet> createState() => _ShopFilterSheetState();
}

class _ShopFilterSheetState extends State<ShopFilterSheet> {
  late String _category = widget.initialFilters.categoryId ?? '';
  late ProductMode? _mode = widget.initialFilters.mode;
  late ShopSort _sort = widget.initialFilters.sort;
  late final _min = TextEditingController(
    text: ShopFilters.formatPrice(widget.initialFilters.minPriceMinor),
  );
  late final _max = TextEditingController(
    text: ShopFilters.formatPrice(widget.initialFilters.maxPriceMinor),
  );
  String? _error;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _category = '';
      _mode = null;
      _sort = ShopSort.featured;
      _min.clear();
      _max.clear();
      _error = null;
    });
  }

  void _apply() {
    final min = ShopFilters.parsePrice(_min.text);
    final max = ShopFilters.parsePrice(_max.text);
    if ((_min.text.trim().isNotEmpty && min == null) ||
        (_max.text.trim().isNotEmpty && max == null) ||
        (min != null && max != null && min > max)) {
      setState(() => _error = 'shop.invalidPriceRange'.tr);
      return;
    }
    Navigator.of(context).pop(ShopFilters(
      categoryId: _category.isEmpty ? null : _category,
      mode: _mode,
      minPriceMinor: min,
      maxPriceMinor: max,
      sort: _sort,
    ));
  }

  @override
  Widget build(BuildContext context) => Theme(
      data: FilterSheetTheme.light(), child: Builder(builder: _buildSheet));

  Widget _buildSheet(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 10.h),
            Container(
              width: 32.w,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(18.w, 6.h, 8.w, 6.h),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'shop.filtersTitle'.tr,
                      style: keyboardOpen
                          ? Theme.of(context).textTheme.titleMedium
                          : Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('shop-filters-close'),
                    tooltip:
                        MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 22),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 20.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('shop.customizationType'.tr,
                        style: Theme.of(context).textTheme.titleMedium),
                    SizedBox(height: 8.h),
                    _HorizontalOptions(
                      key: const ValueKey('shop-filter-types-row'),
                      children: [
                        ShopFilterChip(
                          key: const ValueKey('shop-filter-type-all'),
                          label: 'shop.allTypes'.tr,
                          selected: _mode == null,
                          selectedColor: AppColors.paper,
                          onTap: () => setState(() => _mode = null),
                        ),
                        for (final mode in ProductMode.values)
                          if (mode != ProductMode.catalog)
                            ShopFilterChip(
                              key: ValueKey('shop-filter-type-${mode.name}'),
                              label: 'shop.type.${mode.name}'.tr,
                              selected: _mode == mode,
                              selectedColor: AppColors.paper,
                              onTap: () => setState(() => _mode = mode),
                            ),
                      ],
                    ),
                    SizedBox(height: 14.h),
                    Text('shop.price'.tr,
                        style: Theme.of(context).textTheme.titleMedium),
                    SizedBox(height: 8.h),
                    AnimatedBuilder(
                      animation: Listenable.merge([_min, _max]),
                      builder: (context, _) => _HorizontalOptions(
                        key: const ValueKey('shop-filter-prices-row'),
                        children: [
                          for (final preset in ShopPriceRange.values)
                            ShopFilterChip(
                              label: preset.labelKey.tr,
                              selectedColor: AppColors.paper,
                              selected: (_min.text.isEmpty ||
                                      ShopFilters.parsePrice(_min.text) !=
                                          null) &&
                                  (_max.text.isEmpty ||
                                      ShopFilters.parsePrice(_max.text) !=
                                          null) &&
                                  ShopFilters.parsePrice(_min.text) ==
                                      preset.min &&
                                  ShopFilters.parsePrice(_max.text) ==
                                      preset.max,
                              onTap: () {
                                _min.text = ShopFilters.formatPrice(preset.min);
                                _max.text = ShopFilters.formatPrice(preset.max);
                                setState(() => _error = null);
                              },
                            ),
                        ],
                      ),
                    ),
                    SizedBox(height: 12.h),
                    LayoutBuilder(builder: (context, constraints) {
                      final stacked = constraints.maxWidth < 280 ||
                          MediaQuery.textScalerOf(context).scale(1) > 1.35;
                      final fields = [
                        FilterSheetTextField(
                          key: const ValueKey('shop-filter-min-price'),
                          controller: _min,
                          label: 'shop.minPrice'.tr,
                          fillColor: AppColors.paper,
                          hint: '0.00',
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                        ),
                        FilterSheetTextField(
                          key: const ValueKey('shop-filter-max-price'),
                          controller: _max,
                          label: 'shop.maxPrice'.tr,
                          fillColor: AppColors.paper,
                          hint: '100.00',
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                        ),
                      ];
                      return stacked
                          ? Column(children: fields)
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                  Expanded(child: fields[0]),
                                  SizedBox(width: 12.w),
                                  Expanded(child: fields[1]),
                                ]);
                    }),
                    if (_error != null) ...[
                      Text(_error!,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.error)),
                      SizedBox(height: 14.h),
                    ],
                    Text('shop.sortBy'.tr,
                        style: Theme.of(context).textTheme.titleMedium),
                    SizedBox(height: 8.h),
                    _HorizontalOptions(
                      key: const ValueKey('shop-filter-sorts-row'),
                      children: [
                        for (final sort in ShopSort.values)
                          ShopFilterChip(
                            key: ValueKey('shop-filter-sort-${sort.name}'),
                            label: sort.labelKey.tr,
                            selected: _sort == sort,
                            selectedColor: AppColors.paper,
                            onTap: () => setState(() => _sort = sort),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(18.w, 12.h, 18.w, 8.h),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilterSheetButton(
                    key: const ValueKey('shop-filters-apply'),
                    label: 'shop.applyFilters'.tr,
                    expand: true,
                    compact: keyboardOpen,
                    onPressed: _apply,
                  ),
                  TextButton(
                    key: const ValueKey('shop-filters-reset'),
                    onPressed: _reset,
                    child: Text(
                      'shop.clearFilters'.tr,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HorizontalOptions extends StatelessWidget {
  const _HorizontalOptions({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var index = 0; index < children.length; index++) ...[
            if (index > 0) SizedBox(width: 6.w),
            children[index],
          ],
        ],
      ),
    );
  }
}
