import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../theme/app_colors.dart';

/// Small badge used by the bag tab and top-bar shortcut. The width is not fixed
/// so multi-digit values and 99+ are not clipped.
class BagBadge extends StatelessWidget {
  const BagBadge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final label = count > 99 ? '99+' : '$count';
    return Container(
      constraints: BoxConstraints(minWidth: 18.w, minHeight: 18.w),
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.coral,
        borderRadius: BorderRadius.circular(99.r),
      ),
      child: Text(
        label,
        maxLines: 1,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.paper,
              fontSize: 10.sp,
              height: 1.1,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
            ),
      ),
    );
  }
}
