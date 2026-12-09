import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/product_detail.dart';
import '../../shared/app_assets.dart';
import '../../shared/widgets/foundation/app_image.dart';
import '../../shared/widgets/foundation/app_notice.dart';
import '../../shared/widgets/foundation/ui_v1_widgets.dart';
import '../../theme/app_colors.dart';
import '../orders/order_image_preview.dart';

Future<bool> openProductLink(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) return false;
  try { return await launchUrl(uri, mode: LaunchMode.inAppBrowserView); }
  catch (_) { return false; }
}

class ProductGallery extends StatefulWidget {
  const ProductGallery({super.key, required this.product});
  final ProductDetail product;
  @override
  State<ProductGallery> createState() => _ProductGalleryState();
}

class _ProductGalleryState extends State<ProductGallery> {
  final _pages = PageController();
  int _index = 0;
  @override
  void dispose() { _pages.dispose(); super.dispose(); }

  void _openGallery() {
    final slides = <OrderPreviewImage>[];
    var initial = 0;
    for (var index = 0; index < widget.product.media.length; index++) {
      final item = widget.product.media[index];
      if (item.isVideo || item.url.isEmpty) continue;
      if (index == _index) initial = slides.length;
      slides.add(OrderPreviewImage(provider: NetworkImage(item.url), title: item.name));
    }
    if (slides.isEmpty) return;
    showOrderImagePreview(
      context,
      provider: slides[initial].provider,
      title: slides[initial].title,
      images: slides,
      initialIndex: initial,
    );
  }

  Widget _zoomable(String? url, String label, Widget child, {VoidCallback? onTap}) {
    if (url == null || url.isEmpty) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap ?? () => showOrderImagePreview(context, provider: NetworkImage(url), title: label),
      child: child,
    );
  }

  Widget _media(ProductMedia media, {bool thumbnail = false}) {
    if (!media.isVideo) {
      final image = AppImage(url: media.url, semanticLabel: media.name,
        fit: BoxFit.contain, fallbackIcon: AppAssets.iconImage,
        fallbackBackground: AppColors.productSurface);
      if (thumbnail) return image;
      return _zoomable(media.url, media.name, image, onTap: _openGallery);
    }
    return ColoredBox(color: AppColors.productSurface,
      child: Center(child: thumbnail ? const Icon(Icons.play_circle_outline)
        : TextButton.icon(onPressed: () async {
            if (!await openProductLink(media.url)) {
              AppNotice.error(ui('Could not open this video.', '暂时无法播放此视频。'));
            }
          }, icon: Icon(Icons.play_circle_outline, size: 38.w),
          label: Text(ui('Play video', '播放视频'), style: TextStyle(fontSize: 15.sp)))));
  }

  @override
  Widget build(BuildContext context) {
    final media = widget.product.media;
    final height = 291.w.clamp(140.0, MediaQuery.sizeOf(context).height * .45);
    return Column(children: [
      SizedBox(height: height, child: Stack(fit: StackFit.expand, children: [
        if (media.isEmpty)
          _zoomable(widget.product.imageUrl, widget.product.title,
            AppImage(url: widget.product.imageUrl, semanticLabel: widget.product.title,
              fit: BoxFit.contain, fallbackIcon: AppAssets.iconImage))
        else PageView.builder(key: const ValueKey('product-gallery'), controller: _pages,
          itemCount: media.length, onPageChanged: (index) => setState(() => _index = index),
          itemBuilder: (_, index) => _media(media[index])),
        if (media.isNotEmpty) Positioned(top: 15.h, right: 17.w,
          child: Container(padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
            decoration: BoxDecoration(color: const Color(0xCCFFFFFF), borderRadius: BorderRadius.circular(20.r)),
            child: Text('${(_index + 1).toString().padLeft(2, '0')} / ${media.length.toString().padLeft(2, '0')}',
              key: const ValueKey('product-gallery-count'), style: TextStyle(fontSize: 13.sp, letterSpacing: 1)))),
      ])),
      if (media.length > 1) SizedBox(height: 69.w,
        child: ListView.separated(scrollDirection: Axis.horizontal,
          padding: EdgeInsets.fromLTRB(20.w, 9.w, 20.w, 0),
          itemCount: media.length, separatorBuilder: (_, __) => SizedBox(width: 8.w),
          itemBuilder: (_, index) => Semantics(button: true, selected: index == _index,
            label: media[index].name,
            child: InkWell(key: ValueKey('product-media-$index'),
              onTap: () => _pages.jumpToPage(index),
              child: Container(width: 60.w, clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: AppColors.paper,
                  borderRadius: BorderRadius.circular(5.r),
                  border: Border.all(color: index == _index ? AppColors.ink : AppColors.border,
                    width: index == _index ? 1.5 : 1)),
                child: Padding(padding: EdgeInsets.all(2.w), child: _media(media[index], thumbnail: true))))))),
    ]);
  }
}
