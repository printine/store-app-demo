import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/pod/pod_gallery.dart';
import 'package:printine/app/core/pod/pod_host.dart';
import 'package:printine/app/core/pod/pod_repository.dart';
import 'package:printine/app/data/models/product_detail.dart';
import 'package:printine/app/data/models/product_summary.dart';

import 'pod_network_test.dart' show PodAdapter, jsonResponse, podApi;

void main() {
  test('approved originals join by view ID, independent of gallery order', () {
    const product = ProductDetail(
      id: 'product',
      slug: 'hat',
      title: 'Hat',
      imageUrl: '/cover',
      mode: ProductMode.easyCustomize,
      variants: [],
      media: [
        ProductMedia(
            id: 'source:view:back', url: '/back', type: 'image', name: 'Back'),
        ProductMedia(
            id: 'upload:cover', url: '/cover', type: 'image', name: 'Cover'),
        ProductMedia(
            id: 'source:view:side', url: '/video', type: 'video', name: 'Side'),
        ProductMedia(
            id: 'source:view:front',
            url: '/front',
            type: 'image',
            name: 'Front'),
      ],
    );
    expect(
        podOriginalGallery(product, {
          'previewViews': [
            {'viewId': 'front'},
            {'viewId': 'back'},
            {'viewId': 'side'},
          ]
        }),
        [
          {'viewId': 'front', 'previewUrl': '/front'},
          {'viewId': 'back', 'previewUrl': '/back'},
        ]);
  });

  test(
      'original readiness is accepted only for listed originals at edit version zero',
      () {
    final host = PodHost(
      repository:
          PodRepository(podApi(PodAdapter((_, __) async => jsonResponse({})))),
      initialData: {
        'mode': 'easy_customize',
        'galleryImages': [
          {
            'viewId': 'front',
            'previewUrl': '/api/store/product-media/product/front'
          },
        ]
      },
      onSave: (_, __, ___) async {},
    );
    expect(host.acceptsOriginalPreview('front'), isTrue);
    expect(host.acceptsOriginalPreview('back'), isFalse);
    expect(host.acceptsOriginalPreview(null), isFalse);
    host.editVersion = 1;
    expect(host.acceptsOriginalPreview('front'), isFalse);
  });
}
