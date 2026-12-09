import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../theme/app_colors.dart';
import 'product_controller.dart';

class ProductOptions extends StatelessWidget {
  const ProductOptions({super.key, required this.controller});
  final ProductController controller;

  Widget _choice(String label, bool selected, VoidCallback onTap, {String? color}) => ChoiceChip(
    label: Row(mainAxisSize: MainAxisSize.min, children: [
      if (color != null) ...[
        Container(width: 13.w, height: 13.w, decoration: BoxDecoration(
          shape: BoxShape.circle, color: Color(int.parse('FF${color.substring(1)}', radix: 16)),
          border: Border.all(color: selected ? Colors.white54 : AppColors.border))),
        SizedBox(width: 6.w),
      ],
      Text(label),
    ]),
    selected: selected, showCheckmark: false,
    selectedColor: AppColors.ink, backgroundColor: AppColors.paper,
    side: BorderSide(color: selected ? AppColors.ink : AppColors.border),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5.r)),
    labelStyle: TextStyle(fontSize: 14.sp, color: selected ? AppColors.paper : AppColors.ink),
    onSelected: (_) => onTap(),
  );

  @override
  Widget build(BuildContext context) => Obx(() {
    final product = controller.details;
    final selected = controller.selectedVariant;
    if (product == null || selected == null) return const SizedBox.shrink();
    final options = product.options.where((option) => product.variants.any(
      (variant) => variant.optionValues.containsKey(option.name))).toList();
    return Padding(padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 10.h),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (options.isEmpty) ...[
          Text(ui('Specification', '规格'), style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w500)),
          SizedBox(height: 7.h),
          Wrap(spacing: 8.w, runSpacing: 4.h, children: [
            for (final variant in product.variants) _choice(variant.title.isEmpty ? variant.id : variant.title,
              selected.id == variant.id, () => controller.selectVariant(variant.id)),
          ]),
        ] else for (final option in options) ...[
          Text(option.name, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w500)),
          SizedBox(height: 7.h),
          Wrap(spacing: 8.w, runSpacing: 4.h, children: [
            for (final value in option.values)
              if (product.variants.any((variant) => variant.optionValues[option.name] == value.value))
                _choice(value.value, selected.optionValues[option.name] == value.value,
                  () => controller.chooseOption(option.name, value.value), color: value.colorHex),
          ]),
          SizedBox(height: 12.h),
        ],
      ]));
  });
}
