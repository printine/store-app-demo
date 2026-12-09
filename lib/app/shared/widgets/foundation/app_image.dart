import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../shared/app_assets.dart';
import '../../../theme/app_colors.dart';
import 'app_icon.dart';

enum AppImageLoading { progress, steady }

/// A public product image only. Private images must go through an
/// authenticated image service instead of this widget.
class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.url,
    required this.semanticLabel,
    this.fit = BoxFit.cover,
    this.fallbackBackground = AppColors.oat,
    this.fallbackIcon = AppAssets.iconBag,
    this.loading = AppImageLoading.progress,
    this.showPlaceholderIcon = true,
  });

  final String? url;
  final String semanticLabel;
  final BoxFit fit;
  final Color fallbackBackground;
  final String fallbackIcon;
  final AppImageLoading loading;
  final bool showPlaceholderIcon;

  @override
  Widget build(BuildContext context) {
    final source = url;
    if (source == null || source.isEmpty) {
      return _Fallback(
        background: fallbackBackground,
        semanticLabel: semanticLabel,
        icon: fallbackIcon,
        showIcon: showPlaceholderIcon,
      );
    }

    if (loading == AppImageLoading.steady) {
      return Stack(fit: StackFit.expand, children: [
        ColoredBox(color: fallbackBackground),
        Image.network(
          source,
          fit: fit,
          semanticLabel: semanticLabel,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            if (wasSynchronouslyLoaded || frame != null) return child;
            return const SizedBox.expand();
          },
          errorBuilder: (context, error, stackTrace) => _Fallback(
            background: fallbackBackground,
            semanticLabel: semanticLabel,
            icon: fallbackIcon,
            showIcon: showPlaceholderIcon,
          ),
        ),
      ]);
    }

    return Image.network(
      source,
      fit: fit,
      semanticLabel: semanticLabel,
      filterQuality: FilterQuality.medium,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return _Fallback(
          background: fallbackBackground,
          semanticLabel: semanticLabel,
          icon: fallbackIcon,
          showProgress: true,
        );
      },
      errorBuilder: (context, error, stackTrace) => _Fallback(
        background: fallbackBackground,
        semanticLabel: semanticLabel,
        icon: fallbackIcon,
        showIcon: showPlaceholderIcon,
      ),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({
    required this.background,
    required this.semanticLabel,
    required this.icon,
    this.showProgress = false,
    this.showIcon = true,
  });

  final Color background;
  final String semanticLabel;
  final String icon;
  final bool showProgress;
  final bool showIcon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      image: true,
      child: ColoredBox(
        color: background,
        child: Center(
          child: showProgress
              ? SizedBox(
                  width: 22.w,
                  height: 22.w,
                  child: const CircularProgressIndicator(strokeWidth: 2),
                )
              : showIcon
                  ? AppIcon(
                      icon,
                      size: 34.w,
                      color: AppColors.ink.withOpacity(0.42),
                    )
                  : const SizedBox.shrink(),
        ),
      ),
    );
  }
}
