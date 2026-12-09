import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/models/load_phase.dart';
import '../../../core/network/api_exception.dart';
import '../../../shared/app_assets.dart';
import '../../../theme/app_colors.dart';
import 'app_button.dart';
import 'app_icon.dart';
import 'ui_v1_widgets.dart';

String localizeApiFailure(ApiException? error) {
  if (error is VerificationException) return 'verification.${error.reason}'.tr;
  switch (error?.kind) {
    case ApiFailureKind.network:
      return 'error.network'.tr;
    case ApiFailureKind.timeout:
      return 'error.timeout'.tr;
    case ApiFailureKind.cancelled:
      return 'error.cancelled'.tr;
    case ApiFailureKind.unauthorized:
      return 'error.unauthorized'.tr;
    case ApiFailureKind.forbidden:
      return 'error.forbidden'.tr;
    case ApiFailureKind.notFound:
      return 'error.notFound'.tr;
    case ApiFailureKind.conflict:
      return 'error.conflict'.tr;
    case ApiFailureKind.payloadTooLarge:
      return 'error.payloadTooLarge'.tr;
    case ApiFailureKind.unsupportedMedia:
      return 'error.unsupportedMedia'.tr;
    case ApiFailureKind.rateLimited:
      return 'error.rateLimited'.tr;
    case ApiFailureKind.server:
      return 'error.server'.tr;
    case ApiFailureKind.badResponse:
      return 'error.badResponse'.tr;
    case ApiFailureKind.invalidResponse:
      return 'error.invalidResponse'.tr;
    case ApiFailureKind.unknown:
    case null:
      return 'error.unknown'.tr;
  }
}

class AppLoadingState extends StatelessWidget {
  const AppLoadingState({super.key, this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 40.h, horizontal: 24.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 24.w,
            height: 24.w,
            child: const CircularProgressIndicator(strokeWidth: 2),
          ),
          if (label != null) ...[
            SizedBox(height: 14.h),
            Text(
              label!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.illustration,
    required this.title,
    this.message,
    this.titleStyle,
    this.illustrationWidget,
    this.actions = const [],
  });

  final String illustration;
  final String title;
  final String? message;
  final TextStyle? titleStyle;
  final Widget? illustrationWidget;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 32.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (illustrationWidget != null)
            Padding(
              padding: EdgeInsets.only(top: 16.h, bottom: 20.h),
              child: illustrationWidget!,
            )
          else
            Container(
                width: 80.w,
                height: 80.w,
                margin: EdgeInsets.only(top: 30.h, bottom: 20.h),
                decoration: const BoxDecoration(
                    color: Color(0xFFEFE8DA), shape: BoxShape.circle),
                alignment: Alignment.center,
                child: AppIcon(
                    illustration.contains('network')
                        ? AppAssets.iconGlobe
                        : illustration.contains('not-found')
                            ? AppAssets.iconHelp
                            : illustration.contains('no-products')
                                ? AppAssets.iconShop
                                : AppAssets.iconBag,
                    size: 30.w,
                    color: const Color(0xFFAB9875))),
          Text(
              illustration.contains('not-found')
                  ? '404 · PRINTINE'
                  : 'A LITTLE MOMENT',
              style: Theme.of(context).textTheme.labelSmall),
          SizedBox(height: 8.h),
          Text(
            title,
            textAlign: TextAlign.center,
            style: titleStyle ?? Theme.of(context).textTheme.headlineMedium,
          ),
          if (message != null) ...[
            SizedBox(height: 10.h),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.mutedText,
                  ),
            ),
          ],
          if (actions.isNotEmpty) ...[
            SizedBox(height: 24.h),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12.w,
              runSpacing: 10.h,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}

class AppErrorState extends StatelessWidget {
  const AppErrorState({
    super.key,
    required this.title,
    required this.error,
    this.onRetry,
  });

  final String title;
  final ApiException? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      illustration: AppAssets.illustrationNetworkError,
      title: ui('A little interruption.', '连接暂时中断。'),
      message: ui(
          'We couldn’t load the latest information. Check your connection, then try again.',
          '暂时无法获取最新信息。请检查网络后重试。'),
      actions: [
        if (onRetry != null)
          AppButton(
            label: 'common.retry'.tr,
            onPressed: onRetry,
            leading: AppIcon(
              AppAssets.iconRefresh,
              size: 18.w,
              color: AppColors.paper,
            ),
          ),
      ],
    );
  }
}

class AppAsyncContent extends StatelessWidget {
  const AppAsyncContent({
    super.key,
    required this.phase,
    required this.child,
    required this.empty,
    this.error,
    this.onRetry,
    this.errorTitle,
    this.loadingLabel,
    this.loading,
  });

  final LoadPhase phase;
  final Widget child;
  final Widget empty;
  final ApiException? error;
  final VoidCallback? onRetry;
  final String? errorTitle;
  final String? loadingLabel;
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case LoadPhase.loading:
        return loading ?? AppLoadingState(label: loadingLabel);
      case LoadPhase.ready:
        return child;
      case LoadPhase.empty:
        return empty;
      case LoadPhase.error:
        return AppErrorState(
          title: errorTitle ?? 'error.title'.tr,
          error: error,
          onRetry: onRetry,
        );
    }
  }
}
