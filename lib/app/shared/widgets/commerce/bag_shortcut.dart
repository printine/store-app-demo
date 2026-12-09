import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../app_assets.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_layout.dart';
import '../foundation/app_icon.dart';
import 'bag_badge.dart';

class BagShortcut extends StatelessWidget {
  const BagShortcut({super.key, required this.count, required this.onPressed});
  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'topbar.bagSemantics'.trParams({'count': '$count'}),
        child: InkResponse(
          onTap: onPressed,
          radius: 24.r,
          child: SizedBox(
            width: AppLayout.touchWidth(44),
            height: AppLayout.touchHeight(),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                AppIcon(AppAssets.iconBag, size: 22.w, color: AppColors.ink),
                if (count > 0)
                  Positioned(
                      top: 5.h, right: 2.w, child: BagBadge(count: count)),
              ],
            ),
          ),
        ),
      );
}
