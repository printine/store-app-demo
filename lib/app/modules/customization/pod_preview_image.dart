import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/network/api_client.dart';
import '../../core/services/session_service.dart';
import '../../shared/widgets/foundation/app_image.dart';

class PodPreviewImage extends StatelessWidget {
  const PodPreviewImage(
      {super.key,
      required this.previewUrl,
      this.fallbackUrl,
      required this.title});
  final String? previewUrl, fallbackUrl;
  final String title;
  @override
  Widget build(BuildContext context) => Obx(() => _Preview(
      key:
          ValueKey((previewUrl, Get.find<SessionService>().customer.value?.id)),
      previewUrl: previewUrl,
      fallbackUrl: fallbackUrl,
      title: title));
}

class _Preview extends StatefulWidget {
  const _Preview(
      {super.key, this.previewUrl, this.fallbackUrl, required this.title});
  final String? previewUrl, fallbackUrl;
  final String title;
  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  final _cancel = CancelToken();
  Uint8List? _bytes;
  @override
  void initState() {
    super.initState();
    final url = widget.previewUrl;
    if (url != null)
      Get.find<ApiClient>()
          .getPodResource(url, cancelToken: _cancel)
          .then((resource) {
        if (mounted)
          setState(() {
            _bytes = resource.bytes;
          });
      }).catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) => _bytes == null
      ? AppImage(
          url: widget.fallbackUrl,
          semanticLabel: widget.title,
          fit: BoxFit.contain)
      : Image.memory(_bytes!,
          fit: BoxFit.contain,
          semanticLabel: widget.title,
          errorBuilder: (_, __, ___) =>
              AppImage(url: widget.fallbackUrl, semanticLabel: widget.title));
  @override
  void dispose() {
    _cancel.cancel();
    _bytes = null;
    super.dispose();
  }
}
