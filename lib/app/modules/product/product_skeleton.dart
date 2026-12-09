import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../theme/app_colors.dart';
import '../../shared/widgets/foundation/app_skeleton_shimmer.dart';

/// Layout-matched placeholder with the same sweep as the Shop loading cards.
class ProductDetailSkeleton extends StatelessWidget {
  const ProductDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final gallery = 291.w.clamp(140.0, MediaQuery.sizeOf(context).height * .45);
    return Semantics(
      label: 'product.loading'.tr,
      child: AppSkeletonShimmer(
          child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          _Bone(width: double.infinity, height: gallery, radius: 0),
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 16.h),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Bone(width: double.infinity, height: 22.h),
              SizedBox(height: 8.h),
              _Bone(width: 168.w, height: 22.h),
              SizedBox(height: 8.h),
              _Bone(width: 72.w, height: 18.h),
            ]),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 10.h),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Bone(width: 56.w, height: 14.h),
              SizedBox(height: 7.h),
              Wrap(spacing: 8.w, runSpacing: 8.h, children: [
                _Bone(width: 76.w, height: 32.h, radius: 5.r),
                _Bone(width: 92.w, height: 32.h, radius: 5.r),
                _Bone(width: 68.w, height: 32.h, radius: 5.r),
              ]),
            ]),
          ),
          for (final width in [108.w, 96.w])
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20.w),
              child: Container(
                padding: EdgeInsets.symmetric(vertical: 14.h),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(children: [
                  _Bone(width: width, height: 16.h),
                  const Spacer(),
                  _Bone(width: 100.w, height: 16.h, radius: 2.r),
                ]),
              ),
            ),
        ],
      )),
    );
  }
}

class ProductDetailBottomSkeleton extends StatelessWidget {
  const ProductDetailBottomSkeleton({super.key});

  @override
  Widget build(BuildContext context) => AppSkeletonShimmer(
          child: Row(children: [
        _Bone(width: 118.w, height: 48.h, radius: 6.r),
        SizedBox(width: 11.w),
        Expanded(child: _Bone(height: 48.h, radius: 6.r)),
      ]));
}

class _Bone extends StatelessWidget {
  const _Bone({this.width, this.height, this.radius = 4});

  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFFE9E5DC),
            borderRadius: BorderRadius.circular(radius),
          ),
          child: SizedBox(width: width ?? double.infinity, height: height),
        ),
      );
}
