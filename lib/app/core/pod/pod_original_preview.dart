import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../network/api_exception.dart';

/// Encode only an order preview, without loading the editor or composing art.
Future<({Uint8List bytes, String mime})> podOriginalPreview(Uint8List source,
    {int maximumBytes = 550000}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(source);
  ui.ImageDescriptor? descriptor;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    for (final maximum in [1200, 900, 640, 480, 320, 200]) {
      final scale =
          math.min(1, maximum / math.max(descriptor.width, descriptor.height));
      final codec = await descriptor.instantiateCodec(
          targetWidth: math.max(1, (descriptor.width * scale).round()),
          targetHeight: math.max(1, (descriptor.height * scale).round()));
      try {
        final frame = await codec.getNextFrame();
        try {
          final data =
              await frame.image.toByteData(format: ui.ImageByteFormat.png);
          if (data != null &&
              data.lengthInBytes >= 32 &&
              data.lengthInBytes <= maximumBytes)
            return (
              bytes: data.buffer
                  .asUint8List(data.offsetInBytes, data.lengthInBytes),
              mime: 'image/png'
            );
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    }
    throw const ApiException(ApiFailureKind.unsupportedMedia);
  } finally {
    descriptor?.dispose();
    buffer.dispose();
  }
}
