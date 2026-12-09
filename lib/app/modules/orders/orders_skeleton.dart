import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../shared/widgets/foundation/app_skeleton_shimmer.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../theme/app_colors.dart';

class OrdersListSkeleton extends StatelessWidget {
  const OrdersListSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
      label: ui('Loading orders', '正在加载订单'),
      liveRegion: true,
      child: ExcludeSemantics(
          child: Column(children: [
        for (var index = 0; index < 3; index++)
          Container(
              key: ValueKey('order-skeleton-$index'),
              margin: EdgeInsets.only(bottom: 12.h),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 15.h),
              decoration: BoxDecoration(
                  color: AppColors.paper,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(12.r)),
              child: AppSkeletonShimmer(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                    Row(children: [
                      Expanded(
                          child: Align(
                              alignment: Alignment.centerLeft,
                              child: AppSkeletonBlock(
                                  width: 116.w, height: 15.h))),
                      SizedBox(width: 10.w),
                      AppSkeletonBlock(width: 84.w, height: 23.h, radius: 99.r),
                    ]),
                    SizedBox(height: 7.h),
                    Align(
                        alignment: Alignment.centerLeft,
                        child: AppSkeletonBlock(width: 96.w, height: 12.h)),
                    Padding(
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppSkeletonBlock(
                                  width: 76.w, height: 76.w, radius: 8.r),
                              SizedBox(width: 12.w),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                    AppSkeletonBlock(height: 14.h),
                                    SizedBox(height: 7.h),
                                    FractionallySizedBox(
                                        widthFactor: .72,
                                        alignment: Alignment.centerLeft,
                                        child: AppSkeletonBlock(height: 14.h)),
                                    SizedBox(height: 7.h),
                                    FractionallySizedBox(
                                        widthFactor: .48,
                                        alignment: Alignment.centerLeft,
                                        child: AppSkeletonBlock(height: 12.h)),
                                  ])),
                            ])),
                    const Divider(height: 1, color: AppColors.border),
                    SizedBox(height: 13.h),
                    Row(children: [
                      AppSkeletonBlock(width: 54.w, height: 12.h),
                      const Spacer(),
                      AppSkeletonBlock(width: 65.w, height: 16.h),
                    ]),
                  ]))),
      ])));
}
