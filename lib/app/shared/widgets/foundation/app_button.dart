import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../theme/app_colors.dart';

enum AppButtonVariant { primary, secondary, text }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.leading,
    this.trailing,
    this.busy = false,
    this.expand = false,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final Widget? leading;
  final Widget? trailing;
  final bool busy;
  final bool expand;
  final bool compact;

  bool get _enabled => onPressed != null && !busy;

  @override
  Widget build(BuildContext context) {
    final trailingIcon = trailing ??
        (expand && variant == AppButtonVariant.primary
            ? Icon(Icons.arrow_forward, size: 16.w)
            : null);
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (busy) ...[
          SizedBox(
            width: 16.w,
            height: 16.w,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: variant == AppButtonVariant.primary
                  ? AppColors.paper
                  : AppColors.ink,
            ),
          ),
          SizedBox(width: 10.w),
        ] else if (leading != null) ...[
          leading!,
          SizedBox(width: 13.w),
        ],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w500),
          ),
        ),
        if (trailingIcon != null && !busy) ...[
          SizedBox(width: 13.w),
          trailingIcon,
        ],
      ],
    );

    final radius = BorderRadius.circular(6.r);
    final padding = EdgeInsets.symmetric(
      horizontal: (compact ? 12 : 18).w,
      vertical: compact ? 8.h : (variant == AppButtonVariant.text ? 9.h : 10.h),
    );
    final minimumSize = Size(48.w, (compact ? 44 : 48).h);

    switch (variant) {
      case AppButtonVariant.primary:
        return FilledButton(
          onPressed: _enabled ? onPressed : null,
          style: FilledButton.styleFrom(
            padding: padding,
            minimumSize: minimumSize,
            shape: RoundedRectangleBorder(borderRadius: radius),
          ),
          child: content,
        );
      case AppButtonVariant.secondary:
        return OutlinedButton(
          onPressed: _enabled ? onPressed : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.ink,
            side: const BorderSide(color: AppColors.border),
            padding: padding,
            minimumSize: minimumSize,
            shape: RoundedRectangleBorder(borderRadius: radius),
          ),
          child: content,
        );
      case AppButtonVariant.text:
        return TextButton(
          onPressed: _enabled ? onPressed : null,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.ink,
            padding: padding,
            minimumSize: compact ? minimumSize : Size(48.w, 48.h),
          ),
          child: content,
        );
    }
  }
}
