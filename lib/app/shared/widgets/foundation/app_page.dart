import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../shared/app_assets.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_layout.dart';
import 'app_icon.dart';

class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    this.title,
    this.showBack = false,
    this.showLogo = false,
    this.actions = const [],
    this.onBack,
  }) : assert(title != null || showLogo, 'Provide a title or the logo');

  final String? title;
  final bool showBack;
  final bool showLogo;
  final List<Widget> actions;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => Size.fromHeight(AppLayout.topBarHeight);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.paper,
      child: SafeArea(
        bottom: false,
        child: Container(
          constraints: BoxConstraints(minHeight: AppLayout.topBarHeight),
          padding: EdgeInsets.symmetric(horizontal: 9.w),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              if (showBack)
                IconButton(
                  onPressed: onBack ?? () => Get.back(),
                  tooltip: 'common.back'.tr,
                  icon: AppIcon(AppAssets.iconBack, size: 22.w),
                )
              else
                SizedBox(width: 8.w),
              if (showLogo)
                Expanded(
                    child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: AppIllustration(
                              AppAssets.logo,
                              width: 142.w,
                              height: 28.w,
                              semanticsLabel: 'app.name'.tr,
                            ))))
              else if (title != null)
                Expanded(
                  child: Text(
                    title!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 17.sp, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                )
              else
                const Spacer(),
              if (!showLogo && title == null) const Spacer(),
              if (!showLogo && title != null && showBack && actions.isEmpty)
                const SizedBox(width: 48),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}

class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.child,
    this.topBar,
    this.padding = EdgeInsets.zero,
    this.bottomAction,
  });

  final Widget child;
  final AppTopBar? topBar;
  final EdgeInsetsGeometry padding;
  final Widget? bottomAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: topBar,
      resizeToAvoidBottomInset: true,
      bottomNavigationBar: bottomAction == null
          ? null
          : Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Material(
                color: AppColors.paper,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                          horizontal: 20.w, vertical: 10.h),
                      child: bottomAction!,
                    ),
                  ),
                ),
              ),
            ),
      body: SafeArea(
        top: false,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
