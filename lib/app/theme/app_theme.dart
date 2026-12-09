import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'app_colors.dart';

/// UI v1 styling with a readable native-app type scale.
abstract final class AppTheme {
  static const systemUiOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: AppColors.paper,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemStatusBarContrastEnforced: false,
  );

  static ThemeData light() {
    final base = ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: AppColors.paper,
        fontFamily: 'Arial');
    TextStyle serif(double size, double height, {double spacing = 0}) =>
        TextStyle(
            fontFamily: 'Georgia',
            fontFamilyFallback: const ['Times New Roman', 'serif'],
            fontSize: size.sp,
            height: height,
            fontWeight: FontWeight.w400,
            letterSpacing: spacing,
            color: AppColors.ink);
    TextStyle bodyStyle(double size, double height,
            {FontWeight weight = FontWeight.w400,
            Color color = AppColors.ink,
            double spacing = 0}) =>
        TextStyle(
            fontFamily: 'Arial',
            fontFamilyFallback: const ['Helvetica', 'sans-serif'],
            fontSize: size.sp,
            height: height,
            fontWeight: weight,
            color: color,
            letterSpacing: spacing);
    final text = base.textTheme.copyWith(
      displayLarge: serif(44, .99, spacing: -1.6),
      displayMedium: serif(32, 1.1, spacing: -.9),
      headlineMedium: serif(32, 1.12, spacing: -.8),
      headlineSmall: serif(23, 1.15, spacing: -.5),
      titleLarge: bodyStyle(20, 1.35, weight: FontWeight.w600),
      titleMedium: bodyStyle(18, 1.4, weight: FontWeight.w600),
      bodyLarge: bodyStyle(16, 1.6),
      bodyMedium: bodyStyle(16, 1.6, color: AppColors.mutedText),
      bodySmall: bodyStyle(13, 1.5, color: AppColors.mutedText),
      labelLarge: bodyStyle(15, 1.4, weight: FontWeight.w500),
      labelSmall:
          bodyStyle(12, 1.4, color: const Color(0xFF9C8B70), spacing: 1.1),
    );
    final scheme = const ColorScheme.light(
        primary: AppColors.ink,
        onPrimary: AppColors.paper,
        secondary: AppColors.coral,
        onSecondary: AppColors.paper,
        surface: AppColors.paper,
        onSurface: AppColors.ink,
        outline: AppColors.border,
        error: AppColors.error);
    return base.copyWith(
      colorScheme: scheme,
      appBarTheme: const AppBarTheme(
        systemOverlayStyle: systemUiOverlayStyle,
      ),
      textTheme: text,
      dividerColor: AppColors.border,
      dividerTheme: const DividerThemeData(
          color: AppColors.border, thickness: 1, space: 1),
      iconTheme: const IconThemeData(color: AppColors.ink, size: 21),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              backgroundColor: AppColors.ink,
              foregroundColor: AppColors.paper,
              minimumSize: const Size(48, 45),
              textStyle: text.labelLarge,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6)))),
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF8D7B5D),
              minimumSize: const Size(44, 44),
              textStyle: text.bodySmall)),
      checkboxTheme: CheckboxThemeData(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(1)),
          fillColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected) ? AppColors.ink : null)),
      progressIndicatorTheme:
          const ProgressIndicatorThemeData(color: AppColors.ink),
      snackBarTheme: const SnackBarThemeData(
          backgroundColor: AppColors.ink,
          contentTextStyle: TextStyle(color: AppColors.paper)),
    );
  }
}
