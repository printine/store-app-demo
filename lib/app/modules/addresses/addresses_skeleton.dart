import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../shared/widgets/foundation/app_skeleton_shimmer.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../theme/app_colors.dart';

class AddressesListSkeleton extends StatelessWidget {
  const AddressesListSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
      label: ui('Loading addresses', '正在加载地址'),
      liveRegion: true,
      child: ExcludeSemantics(
          child: Column(children: [
        for (var index = 0; index < 3; index++)
          Container(
              key: ValueKey('address-skeleton-$index'),
              margin: EdgeInsets.only(bottom: 12.h),
              padding: EdgeInsets.all(15.w),
              decoration: BoxDecoration(
                  color: AppColors.paper,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(7.r)),
              child: AppSkeletonShimmer(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                    Row(children: [
                      Expanded(
                          child: Align(
                              alignment: Alignment.centerLeft,
                              child: AppSkeletonBlock(
                                  width: 112.w, height: 17.h))),
                      SizedBox(width: 10.w),
                      AppSkeletonBlock(width: 58.w, height: 22.h, radius: 99.r),
                    ]),
                    SizedBox(height: 12.h),
                    for (final fraction in [.85, .64, .36, .48]) ...[
                      FractionallySizedBox(
                          widthFactor: fraction,
                          alignment: Alignment.centerLeft,
                          child: AppSkeletonBlock(height: 12.h)),
                      SizedBox(height: 8.h),
                    ],
                    const Divider(),
                    SizedBox(height: 8.h),
                    Wrap(spacing: 18.w, runSpacing: 10.h, children: [
                      for (final width in [30.w, 80.w, 44.w])
                        AppSkeletonBlock(width: width, height: 13.h),
                    ]),
                  ]))),
      ])));
}
