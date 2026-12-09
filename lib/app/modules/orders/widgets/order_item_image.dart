import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/order_access_service.dart';
import '../../../core/services/session_service.dart';
import '../../../shared/app_assets.dart';
import '../../../shared/widgets/foundation/app_image.dart';
import '../../../theme/app_colors.dart';

/// Like Web, prefer the purchased item's private preview. Image bytes are
/// fetched through Dio with authentication, held in memory, and evicted when
/// the widget or account identity changes. Public covers are a fallback.
class OrderItemImage extends StatelessWidget {
  const OrderItemImage(
      {super.key,
      required this.title,
      this.orderNo,
      this.previewUrl,
      this.imageUrl,
      this.onTap});

  final String title;
  final String? orderNo;
  final String? previewUrl;
  final String? imageUrl;

  /// Called with the provider to show when the loaded image is tapped. Tapping
  /// before the image is available does nothing, so the preview never opens on
  /// a placeholder.
  final void Function(ImageProvider provider, String semanticLabel)? onTap;

  @override
  Widget build(BuildContext context) {
    Widget image(Object? customer) {
      final api = Get.isRegistered<ApiClient>() ? Get.find<ApiClient>() : null;
      final guestToken =
          orderNo != null && Get.isRegistered<OrderAccessService>()
              ? Get.find<OrderAccessService>().tokenFor(orderNo!)
              : null;
      return _PrivateOrderImage(
        key: ValueKey((customer, api?.sessionTransport.tokens?.generation)),
        api: api,
        title: title,
        previewUrl: previewUrl,
        imageUrl: imageUrl,
        guestAccessToken: guestToken,
        canLoad: customer != null || guestToken != null,
        onTap: onTap,
      );
    }

    if (Get.isRegistered<SessionService>()) {
      final session = Get.find<SessionService>();
      return Obx(() => image(session.customer.value));
    }
    return image(null);
  }
}

class _PrivateOrderImage extends StatefulWidget {
  const _PrivateOrderImage(
      {super.key,
      required this.api,
      required this.title,
      required this.previewUrl,
      required this.imageUrl,
      required this.guestAccessToken,
      required this.canLoad,
      required this.onTap});

  final ApiClient? api;
  final String title;
  final String? previewUrl;
  final String? imageUrl;
  final String? guestAccessToken;
  final bool canLoad;
  final void Function(ImageProvider provider, String semanticLabel)? onTap;

  @override
  State<_PrivateOrderImage> createState() => _PrivateOrderImageState();
}

class _PrivateOrderImageState extends State<_PrivateOrderImage> {
  CancelToken? _cancel;
  MemoryImage? _image;
  bool _loading = false;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_PrivateOrderImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.api != oldWidget.api ||
        widget.previewUrl != oldWidget.previewUrl ||
        widget.canLoad != oldWidget.canLoad ||
        widget.guestAccessToken != oldWidget.guestAccessToken) _load();
  }

  Future<void> _load() async {
    final version = ++_version;
    _cancel?.cancel();
    final oldImage = _image;
    if (oldImage != null) unawaited(oldImage.evict());
    _image = null;
    _loading = false;
    final api = widget.api;
    final preview = widget.previewUrl;
    if (api == null || preview == null || !widget.canLoad) return;
    final cancel = CancelToken();
    _cancel = cancel;
    _loading = true;
    try {
      final bytes = await api.getOrderPreview(preview,
          guestAccessToken: widget.guestAccessToken, cancelToken: cancel);
      if (!mounted || version != _version) return;
      setState(() {
        _image = MemoryImage(bytes);
        _loading = false;
      });
    } catch (_) {
      if (mounted && version == _version) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _version++;
    _cancel?.cancel();
    final image = _image;
    if (image != null) unawaited(image.evict());
    super.dispose();
  }

  Widget _fallback() => AppImage(
        url: widget.imageUrl,
        semanticLabel: widget.title,
        fit: BoxFit.contain,
        fallbackBackground: AppColors.productSurface,
        fallbackIcon: AppAssets.iconImage,
      );

  /// Wraps whatever is drawn so a tap opens the preview for the exact provider
  /// on screen: the authenticated [MemoryImage] when the private preview
  /// loaded, otherwise the public cover.
  Widget _tappable(Widget child, ImageProvider? provider) {
    final onTap = widget.onTap;
    if (onTap == null || provider == null) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(provider, widget.title),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading)
      return ColoredBox(
          color: AppColors.productSurface,
          child: Center(
              child: SizedBox(
                  width: 22.w,
                  height: 22.w,
                  child: const CircularProgressIndicator(strokeWidth: 2))));
    final image = _image;
    if (image == null) {
      final url = widget.imageUrl;
      // Only a public cover is available; it can be previewed as-is.
      final provider =
          url == null || url.isEmpty ? null : NetworkImage(url);
      return _tappable(_fallback(), provider);
    }
    return ColoredBox(
        color: AppColors.productSurface,
        child: _tappable(
            Image(
                image: image,
                fit: BoxFit.contain,
                semanticLabel: widget.title,
                errorBuilder: (_, __, ___) => _fallback()),
            image));
  }
}
