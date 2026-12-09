import 'dart:math' as math;

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../theme/app_colors.dart';

/// Shared pull-to-refresh shell. Callers provide a scroll view that uses the
/// supplied physics, so empty and short lists remain pullable.
class AppRefreshView extends StatelessWidget {
  const AppRefreshView({
    super.key,
    required this.onRefresh,
    required this.builder,
    this.onLoad,
  });

  final Future<IndicatorResult> Function() onRefresh;
  final Future<IndicatorResult> Function()? onLoad;
  final Widget Function(BuildContext context, ScrollPhysics physics) builder;

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppColors.mutedText,
        );
    // Bound messages at large text sizes while keeping the header's icon and
    // text together as one centered group.
    final indicatorTextWidth =
        math.max(80.0, math.min(320.0, MediaQuery.sizeOf(context).width - 120));
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final headerOffset = math.max(64.0, 64.h * textScale);
    final footerOffset = math.max(56.0, 56.h * textScale);
    const headerIconWidth = 24.0;
    const headerIconSpacing = 8.0;
    return EasyRefresh.builder(
      onRefresh: onRefresh,
      onLoad: onLoad,
      header: ClassicHeader(
        triggerOffset: headerOffset,
        dragText: 'refresh.pull'.tr,
        armedText: 'refresh.release'.tr,
        readyText: 'refresh.refreshing'.tr,
        processingText: 'refresh.refreshing'.tr,
        processedText: 'refresh.done'.tr,
        failedText: 'refresh.failed'.tr,
        noMoreText: 'refresh.noMore'.tr,
        showMessage: false,
        backgroundColor: AppColors.paper,
        textStyle: textStyle,
        iconDimension: headerIconWidth,
        spacing: headerIconSpacing,
        textBuilder: (_, __, label) => IntrinsicWidth(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: indicatorTextWidth),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: textStyle,
            ),
          ),
        ),
        iconTheme: const IconThemeData(color: AppColors.ink, size: 20),
        progressIndicatorSize: 20,
      ),
      footer: onLoad == null
          ? null
          : ClassicFooter(
              triggerOffset: footerOffset,
              dragText: 'refresh.loadPull'.tr,
              armedText: 'refresh.loadPull'.tr,
              readyText: 'refresh.loading'.tr,
              processingText: 'refresh.loading'.tr,
              processedText: 'refresh.loadDone'.tr,
              noMoreText: 'refresh.loadNoMore'.tr,
              failedText: 'refresh.loadFailed'.tr,
              showMessage: false,
              backgroundColor: AppColors.paper,
              textDimension: indicatorTextWidth,
              iconDimension: 0,
              spacing: 0,
              pullIconBuilder: (_, __, ___) => const SizedBox.shrink(),
              textBuilder: (_, __, label) => SizedBox(
                width: indicatorTextWidth,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: textStyle,
                ),
              ),
            ),
      childBuilder: builder,
    );
  }
}
