import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../theme/app_colors.dart';

/// The eyebrow/title/lede hierarchy used by the ui-v1 secondary pages.
class AppFlowHeading extends StatelessWidget {
  const AppFlowHeading({
    super.key,
    required this.eyebrow,
    required this.title,
    this.message,
  });

  final String eyebrow;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: 22.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(eyebrow,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 12.sp,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w400,
                    )),
            SizedBox(height: 8.h),
            Text(title, style: Theme.of(context).textTheme.headlineMedium),
            if (message != null) ...[
              SizedBox(height: 10.h),
              Text(message!,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.mutedText,
                        height: 1.6,
                      )),
            ],
          ],
        ),
      );
}
