import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../theme/app_colors.dart';

/// One centered, non-blocking result toast. New messages replace old ones.
abstract final class AppNotice {
  static Future<void> Function()? _latest;
  static bool _presenting = false;

  static TransitionBuilder init() {
    EasyLoading.instance
      ..loadingStyle = EasyLoadingStyle.custom
      ..backgroundColor = AppColors.ink.withOpacity(.94)
      ..textColor = Colors.white
      ..indicatorColor = Colors.white
      ..progressColor = Colors.white
      ..boxShadow = const []
      ..radius = 12.r
      ..contentPadding = EdgeInsets.symmetric(horizontal: 24.w, vertical: 20.h)
      ..textPadding = EdgeInsets.only(bottom: 12.h)
      ..textAlign = TextAlign.center
      ..textStyle = TextStyle(
          fontFamily: 'Arial',
          fontSize: 15.sp,
          height: 1.4,
          color: Colors.white)
      ..maskType = EasyLoadingMaskType.none
      ..userInteractions = true
      ..dismissOnTap = false
      ..toastPosition = EasyLoadingToastPosition.center
      ..animationDuration = const Duration(milliseconds: 180)
      ..successWidget = Icon(Icons.check_circle_outline_rounded,
          size: 38.w, color: const Color(0xFFB8D5AB))
      ..errorWidget = Icon(Icons.highlight_off_rounded,
          size: 38.w, color: const Color(0xFFFFA48F))
      ..infoWidget = Icon(Icons.info_outline_rounded,
          size: 38.w, color: const Color(0xFFC8D3F5));
    return EasyLoading.init();
  }

  static void success(String message) => _show(() =>
      EasyLoading.showSuccess(message, duration: const Duration(seconds: 2)));

  static void error(String message) => _show(() =>
      EasyLoading.showError(message, duration: const Duration(seconds: 4)));

  static void info(String message) => _show(() =>
      EasyLoading.showInfo(message, duration: const Duration(seconds: 3)));

  static void _show(Future<void> Function() show) {
    _latest = show;
    if (_presenting) return;
    _presenting = true;
    unawaited(_present());
  }

  static Future<void> _present() async {
    try {
      // Finish the entry animation before replacing the library's toast.
      // Only retain the newest message arriving during that animation.
      while (_latest != null) {
        final show = _latest!;
        _latest = null;
        await show();
      }
    } finally {
      _presenting = false;
    }
  }
}
