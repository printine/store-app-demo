import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../shared/widgets/foundation/app_skeleton_shimmer.dart';

class HomeCategorySkeleton extends StatelessWidget {
  const HomeCategorySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final width =
        88.w * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    final fontSize = MediaQuery.textScalerOf(context).scale(14.sp);
    return Semantics(
      label: 'home.loading'.tr,
      child: ExcludeSemantics(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: AppSkeletonShimmer(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < 4; i++)
                Padding(
                  padding: EdgeInsets.only(right: 12.w, top: 4.h, bottom: 4.h),
                  child: SizedBox(
                    width: width,
                    child: Column(children: [
                      _Block(width: width, height: width, radius: 6.r),
                      SizedBox(height: 9.h),
                      SizedBox(
                        height: fontSize * 1.4 * 2,
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _Block(width: width * .72, height: fontSize * .7),
                              _Block(width: width * .48, height: fontSize * .7),
                            ]),
                      ),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.width, required this.height, this.radius = 4});
  final double width, height, radius;

  @override
  Widget build(BuildContext context) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
          color: const Color(0xFFE9E5DC),
          borderRadius: BorderRadius.circular(radius)));
}
