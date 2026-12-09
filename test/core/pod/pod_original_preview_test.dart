import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/pod/pod_original_preview.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<Uint8List> source() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
        .drawPaint(ui.Paint()..color = const ui.Color(0x804080C0));
    final picture = recorder.endRecording();
    final image = await picture.toImage(1800, 900);
    try {
      return (await image.toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
    } finally {
      image.dispose();
      picture.dispose();
    }
  }

  test(
      'native encoding preserves alpha and aspect ratio, bounds resolution and preview bytes',
      () async {
    final result = await podOriginalPreview(await source());
    expect(result.mime, 'image/png');
    expect(result.bytes.length, lessThanOrEqualTo(550000));
    final codec = await ui.instantiateImageCodec(result.bytes);
    final frame = await codec.getNextFrame();
    try {
      expect(frame.image.width, 1200);
      expect(frame.image.height, 600);
      final rgba = (await frame.image
              .toByteData(format: ui.ImageByteFormat.rawStraightRgba))!
          .buffer
          .asUint8List();
      expect(rgba[3], closeTo(128, 1));
    } finally {
      frame.image.dispose();
      codec.dispose();
    }
  });

  test(
      'encoding reduces resolution to meet the limit and rejects an impossible limit',
      () async {
    final image = await source();
    final result = await podOriginalPreview(image, maximumBytes: 1000);
    expect(result.bytes.length, lessThanOrEqualTo(1000));
    final codec = await ui.instantiateImageCodec(result.bytes);
    final frame = await codec.getNextFrame();
    expect(frame.image.width, lessThan(1200));
    frame.image.dispose();
    codec.dispose();
    await expectLater(podOriginalPreview(image, maximumBytes: 32),
        throwsA(isA<ApiException>()));
  });
}
