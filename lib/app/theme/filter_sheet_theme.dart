import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'app_colors.dart';

abstract final class FilterSheetTheme {
  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.paper,
    );
    final textTheme = base.textTheme.copyWith(
      displayLarge: base.textTheme.displayLarge?.copyWith(
        fontSize: 40.sp,
        height: 1.08,
        fontWeight: FontWeight.w400,
        letterSpacing: -1.2,
        color: AppColors.ink,
      ),
      displayMedium: base.textTheme.displayMedium?.copyWith(
        fontSize: 34.sp,
        height: 1.1,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.9,
        color: AppColors.ink,
      ),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontSize: 30.sp,
        height: 1.16,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.5,
        color: AppColors.ink,
      ),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontSize: 22.sp,
        height: 1.2,
        fontWeight: FontWeight.w400,
        color: AppColors.ink,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontSize: 18.sp,
        height: 1.25,
        fontWeight: FontWeight.w500,
        color: AppColors.ink,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 13.sp,
        height: 1.4,
        fontWeight: FontWeight.w500,
        color: AppColors.ink,
      ),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(
        fontSize: 16.sp,
        height: 1.55,
        color: AppColors.ink,
      ),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(
        fontSize: 14.sp,
        height: 1.5,
        color: AppColors.ink,
      ),
      bodySmall: base.textTheme.bodySmall?.copyWith(
        fontSize: 12.sp,
        height: 1.45,
        color: const Color(0xFF746E64),
      ),
      labelLarge: base.textTheme.labelLarge?.copyWith(
        fontSize: 12.sp,
        height: 1.3,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
      ),
      labelSmall: base.textTheme.labelSmall?.copyWith(
        fontSize: 11.sp,
        height: 1.3,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
        color: const Color(0xFF746E64),
      ),
    );

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.ink,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.ink,
      onPrimary: AppColors.paper,
      secondary: AppColors.coral,
      onSecondary: AppColors.paper,
      surface: AppColors.paper,
      onSurface: AppColors.ink,
      outline: AppColors.border,
      error: AppColors.error,
      onError: AppColors.paper,
    );

    return base.copyWith(
      colorScheme: scheme,
      textTheme: textTheme,
      dividerColor: AppColors.border,
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      iconTheme: const IconThemeData(color: AppColors.ink),
      splashFactory: InkRipple.splashFactory,
      visualDensity: VisualDensity.standard,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.ink,
          foregroundColor: AppColors.paper,
          minimumSize: const Size(48, 52),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.ink,
          minimumSize: const Size(48, 48),
          textStyle: textTheme.labelLarge,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.ink,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: TextStyle(color: AppColors.paper),
      ),
    );
  }
}
