import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../theme/app_colors.dart';

enum FilterSheetButtonVariant { primary, secondary, text }

class FilterSheetButton extends StatelessWidget {
  const FilterSheetButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = FilterSheetButtonVariant.primary,
    this.leading,
    this.trailing,
    this.busy = false,
    this.expand = false,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final FilterSheetButtonVariant variant;
  final Widget? leading;
  final Widget? trailing;
  final bool busy;
  final bool expand;
  final bool compact;

  bool get _enabled => onPressed != null && !busy;

  @override
  Widget build(BuildContext context) {
    final trailingIcon = trailing ??
        (expand && variant == FilterSheetButtonVariant.primary
            ? Icon(Icons.arrow_forward, size: 16.w)
            : null);
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy) ...[
          SizedBox(
            width: 16.w,
            height: 16.w,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: variant == FilterSheetButtonVariant.primary
                  ? AppColors.paper
                  : AppColors.ink,
            ),
          ),
          SizedBox(width: 10.w),
        ] else if (leading != null) ...[
          leading!,
          SizedBox(width: (compact ? 6 : 8).w),
        ],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: compact ? TextStyle(fontSize: 13.sp) : null,
          ),
        ),
        if (trailingIcon != null && !busy) ...[
          SizedBox(width: (compact ? 6 : 8).w),
          trailingIcon,
        ],
      ],
    );

    final radius = BorderRadius.circular(6.r);
    final padding = EdgeInsets.symmetric(
      horizontal: (compact ? 12 : 18).w,
      vertical: compact
          ? 8.h
          : (variant == FilterSheetButtonVariant.text ? 10.h : 12.h),
    );
    final minimumSize = Size(48.w, (compact ? 40 : 45).h);

    switch (variant) {
      case FilterSheetButtonVariant.primary:
        return FilledButton(
          onPressed: _enabled ? onPressed : null,
          style: FilledButton.styleFrom(
            padding: padding,
            minimumSize: minimumSize,
            shape: RoundedRectangleBorder(borderRadius: radius),
          ),
          child: content,
        );
      case FilterSheetButtonVariant.secondary:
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
      case FilterSheetButtonVariant.text:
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
