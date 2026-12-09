import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../theme/app_colors.dart';

class ShopFilterChip extends StatelessWidget {
  const ShopFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.selectedColor = AppColors.oat,
    this.selectedBorderColor = AppColors.ink,
    this.selectedLabelColor = AppColors.ink,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color selectedColor;
  final Color selectedBorderColor;
  final Color selectedLabelColor;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: selected ? selectedLabelColor : AppColors.ink,
            fontSize: 13.sp,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
      backgroundColor: AppColors.paper,
      selectedColor: selectedColor,
      side:
          BorderSide(color: selected ? selectedBorderColor : AppColors.border),
      shape: const StadiumBorder(),
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
