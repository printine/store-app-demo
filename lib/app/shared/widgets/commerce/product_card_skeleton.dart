import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../foundation/app_skeleton_shimmer.dart';

/// Keeps the real card's square image and two-line title footprint while loading.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final fontSize = MediaQuery.textScalerOf(context).scale(14.sp);
    return AppSkeletonShimmer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(aspectRatio: 1, child: _Block(radius: 7.r)),
          SizedBox(height: 8.h),
          for (final fraction in [1.0, .7])
            SizedBox(
              height: fontSize * 1.5,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                    widthFactor: fraction, child: _Block(height: fontSize)),
              ),
            ),
          SizedBox(height: 5.h),
          SizedBox(
            height: fontSize * 1.6,
            child: Row(children: [
              Expanded(
                child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: .4,
                    child: _Block(height: fontSize)),
              ),
              _Block(width: 13.w, height: 13.w),
            ]),
          ),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({this.width, this.height, this.radius = 4});

  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
          color: const Color(0xFFE9E5DC),
          borderRadius: BorderRadius.circular(radius)));
}
