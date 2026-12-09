import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Logical minimums that must not shrink with landscape height scaling.
abstract final class AppLayout {
  static const double minTouchTarget = 48;
  static const double minTopBarHeight = 58;

  static double get topBarHeight => math.max(minTopBarHeight, 58.h);

  static double touchWidth([double width = minTouchTarget]) =>
      math.max(width, width.w);

  static double touchHeight([double height = minTouchTarget]) =>
      math.max(height, height.h);

  static Size touchSize(
      [double width = minTouchTarget, double height = minTouchTarget]) {
    return Size(touchWidth(width), touchHeight(height));
  }
}
