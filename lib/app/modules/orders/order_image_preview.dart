import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import '../../theme/app_colors.dart';
import '../../shared/app_assets.dart';
import '../../shared/widgets/foundation/app_icon.dart';

/// One frame in a zoomable preview. Callers pass the provider they already
/// have, including an authenticated [MemoryImage], so the viewer does not
/// fetch the bytes again.
class OrderPreviewImage {
  const OrderPreviewImage({required this.provider, required this.title});

  final ImageProvider provider;
  final String title;
}

/// Full-screen, zoomable product image viewer.
///
/// [provider] is the image to show first. When [images] has more than one
/// entry, the viewer pages horizontally and opens on [initialIndex].
Future<void> showOrderImagePreview(
  BuildContext context, {
  required ImageProvider provider,
  required String title,
  List<OrderPreviewImage>? images,
  int initialIndex = 0,
}) async {
  final pages = images == null || images.isEmpty
      ? [OrderPreviewImage(provider: provider, title: title)]
      : images;
  final index = initialIndex.clamp(0, pages.length - 1);
  await Get.to<void>(
    () => OrderImagePreviewPage(
      images: pages,
      initialIndex: index,
    ),
    fullscreenDialog: true,
    transition: Transition.fadeIn,
    duration: const Duration(milliseconds: 200),
  );
}

class OrderImagePreviewPage extends StatefulWidget {
  const OrderImagePreviewPage({
    super.key,
    required this.images,
    this.initialIndex = 0,
    this.heroTag,
  });

  final List<OrderPreviewImage> images;
  final int initialIndex;
  final String? heroTag;

  @override
  State<OrderImagePreviewPage> createState() => _OrderImagePreviewPageState();
}

class _OrderImagePreviewPageState extends State<OrderImagePreviewPage> {
  PageController? _pages;
  late int _index = widget.initialIndex;

  @override
  void initState() {
    super.initState();
    if (widget.images.length > 1) {
      _pages = PageController(initialPage: widget.initialIndex);
    }
  }

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  PhotoViewGalleryPageOptions _page(BuildContext context, int index) {
    final image = widget.images[index];
    return PhotoViewGalleryPageOptions(
      imageProvider: image.provider,
      minScale: PhotoViewComputedScale.contained,
      maxScale: PhotoViewComputedScale.covered * 3,
      initialScale: PhotoViewComputedScale.contained,
      semanticLabel: image.title,
      heroAttributes: widget.heroTag == null
          ? null
          : PhotoViewHeroAttributes(tag: '${widget.heroTag}-$index'),
      errorBuilder: (context, error, stack) => const Center(
        child: AppIcon(AppAssets.iconImage, size: 48, color: Colors.white54),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.images[_index];
    final photo = widget.images.length == 1
        ? PhotoView(
            imageProvider: current.provider,
            backgroundDecoration: const BoxDecoration(color: AppColors.ink),
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.covered * 3,
            initialScale: PhotoViewComputedScale.contained,
            semanticLabel: current.title,
            loadingBuilder: _loading,
            errorBuilder: (context, error, stack) => const Center(
              child: AppIcon(
                AppAssets.iconImage,
                size: 48,
                color: Colors.white54,
              ),
            ),
          )
        : PhotoViewGallery.builder(
            pageController: _pages,
            itemCount: widget.images.length,
            backgroundDecoration: const BoxDecoration(color: AppColors.ink),
            loadingBuilder: _loading,
            onPageChanged: (index) => setState(() => _index = index),
            builder: _page,
          );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: AppColors.ink,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemStatusBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: AppColors.ink,
        body: Stack(children: [
          Positioned.fill(child: photo),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Semantics(
                  button: true,
                  label: MaterialLocalizations.of(context).closeButtonTooltip,
                  child: IconButton(
                    key: const ValueKey('order-image-preview-close'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                    tooltip:
                        MaterialLocalizations.of(context).closeButtonTooltip,
                  ),
                ),
              ),
            ),
          ),
          if (widget.images.length > 1)
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    '${(_index + 1).toString().padLeft(2, '0')} / ${widget.images.length.toString().padLeft(2, '0')}',
                    key: const ValueKey('order-image-preview-count'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _loading(BuildContext context, ImageChunkEvent? progress) =>
      const Center(
        child: SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
        ),
      );
}
