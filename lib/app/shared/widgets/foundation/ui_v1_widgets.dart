import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../../theme/app_colors.dart';
import '../../../shared/app_assets.dart';
import 'app_icon.dart';
import 'app_button.dart';

String ui(String en, String zh) => Get.locale?.languageCode == 'zh' ? zh : en;
bool get uiChinese => Get.locale?.languageCode == 'zh';
TextStyle uiSerif(double size,
        {double height = 1.12,
        bool italic = false,
        Color color = AppColors.ink}) =>
    TextStyle(
        fontFamily: 'Georgia',
        fontFamilyFallback: const ['Times New Roman', 'serif'],
        fontSize: size.sp,
        fontWeight: FontWeight.w400,
        fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        height: height,
        color: color);

class UiV1Panel extends StatelessWidget {
  const UiV1Panel(
      {super.key, required this.child, this.color = const Color(0xFFF6F2E9)});
  final Widget child;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(vertical: 14.h),
      padding: EdgeInsets.all(15.w),
      decoration: BoxDecoration(
          color: color,
          border: Border.all(color: const Color(0xFFEEE6D7)),
          borderRadius: BorderRadius.circular(7.r)),
      child: child);
}

class UiV1Row extends StatelessWidget {
  const UiV1Row(
      {super.key,
      required this.title,
      required this.onTap,
      this.subtitle,
      this.icon = AppAssets.iconArrow,
      this.extra,
      this.titleFontSize = 16});
  final String title;
  final String? subtitle;
  final String icon;
  final String? extra;
  final double titleFontSize;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
      color: AppColors.paper,
      child: InkWell(
          onTap: onTap,
          child: Container(
              padding: EdgeInsets.symmetric(vertical: 16.h),
              decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFEEE7DB)))),
              child: Row(children: [
                AppIcon(icon, size: 17.w, color: const Color(0xFF95866C)),
                SizedBox(width: 11.w),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          style: TextStyle(
                              fontSize: titleFontSize.sp,
                              color: AppColors.ink)),
                      if (subtitle != null) ...[
                        SizedBox(height: 4.h),
                        Text(subtitle!,
                            style: TextStyle(
                                fontSize: 13.sp,
                                color: const Color(0xFF9A8B74),
                                height: 1.5))
                      ]
                    ])),
                if (extra != null) ...[
                  SizedBox(width: 8.w),
                  Text(extra!,
                      style: TextStyle(
                          fontSize: 12.sp, color: const Color(0xFFAB9B81)))
                ],
                SizedBox(width: 8.w),
                AppIcon(AppAssets.iconChevron,
                    size: 14.w, color: const Color(0xFFAB9F8B)),
              ]))));
}

class UiV1Link extends StatelessWidget {
  const UiV1Link(
      {super.key,
      required this.label,
      required this.onTap,
      this.center = false});
  final String label;
  final VoidCallback? onTap;
  final bool center;
  @override
  Widget build(BuildContext context) => Align(
      alignment: center ? Alignment.center : Alignment.centerLeft,
      child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
              padding: EdgeInsets.symmetric(vertical: 9.h, horizontal: 0)),
          child: Text(label,
              textAlign: center ? TextAlign.center : TextAlign.left,
              style: TextStyle(
                  fontSize: 14.sp,
                  color: const Color(0xFF8D7B5D),
                  decoration: TextDecoration.underline))));
}

Future<bool?> showUiV1Confirm(BuildContext context,
        {required String title,
        required String message,
        required String confirm}) =>
    showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.paper,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r))),
        builder: (context) => SafeArea(
            child: Padding(
                padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 24.h),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                          child: Container(
                              width: 32.w,
                              height: 4,
                              decoration: BoxDecoration(
                                  color: AppColors.border,
                                  borderRadius: BorderRadius.circular(2)))),
                      SizedBox(height: 18.h),
                      Row(children: [
                        Expanded(child: Text(title, style: uiSerif(25))),
                        IconButton(
                            onPressed: () => Navigator.pop(context, false),
                            icon: const Icon(Icons.close, size: 20))
                      ]),
                      SizedBox(height: 12.h),
                      Text(message,
                          style: Theme.of(context).textTheme.bodyMedium),
                      SizedBox(height: 20.h),
                      AppButton(
                          label: confirm,
                          expand: true,
                          onPressed: () => Navigator.pop(context, true)),
                      SizedBox(height: 10.h),
                      AppButton(
                          label: 'common.cancel'.tr,
                          variant: AppButtonVariant.secondary,
                          expand: true,
                          onPressed: () => Navigator.pop(context, false)),
                    ]))));
