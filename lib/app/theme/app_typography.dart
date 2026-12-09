import 'package:flutter_screenutil/flutter_screenutil.dart';

/// One design-time font scaling rule for both the base theme and local page
/// overrides.
///
/// ScreenUtil's width scale is clamped to 0.9–1.2 so tablets and landscape do
/// not inflate all typography. Accessibility text scaling is deliberately not
/// applied here: Flutter's TextScaler still multiplies the resulting font size
/// independently for each Text/MediaQuery.
abstract final class AppTypography {
  static const double minDesignScale = 0.9;
  static const double maxDesignScale = 1.2;

  static double fontSizeResolver(num fontSize, ScreenUtil screen) {
    final scale =
        screen.scaleWidth.clamp(minDesignScale, maxDesignScale).toDouble();
    return fontSize * scale;
  }
}
