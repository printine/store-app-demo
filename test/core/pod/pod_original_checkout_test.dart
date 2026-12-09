import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/pod/pod_gallery.dart';
import 'package:printine/app/core/pod/pod_session.dart';
import 'package:printine/app/data/models/cart_line.dart';
import 'package:printine/app/data/models/product_detail.dart';
import 'package:printine/app/data/models/product_summary.dart';

import 'pod_session_test.dart' show Repository;

const product = ProductDetail(
    id: 'p',
    slug: 'hat',
    title: 'Hat',
    imageUrl: '/cover',
    mode: ProductMode.easyCustomize,
    variants: [
      ProductVariantSummary(id: 'sku', title: 'One', priceCents: 1000)
    ],
    media: [
      ProductMedia(id: 'cover', url: '/cover', type: 'image', name: 'Cover'),
      ProductMedia(
          id: 'source:view:back', url: '/back', type: 'image', name: 'Back'),
      ProductMedia(
          id: 'source:view:front', url: '/front', type: 'image', name: 'Front'),
    ]);

class OriginalRepository extends Repository {
  final documents = <Map<String, dynamic>>[];
  final views = <String>[];
  bool checkout = true;
  @override
  Future<Map<String, dynamic>> context(String productId, String variantId,
          {String? draftId,
          String? modelVariantId,
          CancelToken? cancelToken}) async =>
      {
        'mode': 'easy_customize',
        'capabilities': {'checkout': checkout},
        'previewViews': [
          {'viewId': 'front'},
          {'viewId': 'back'},
          {'viewId': 'side'}
        ],
        'designReference': {
          'design_data': {
            'front': {
              'label': 'Front',
              'object': jsonEncode({
                'objects': [
                  {
                    'id': 'title',
                    'type': 'i-text',
                    'text': 'Original',
                    'left': 23,
                    'fontFamily': 'Family',
                    'customConfig': {'syncKey': 'title'}
                  }
                ]
              })
            }
          }
        },
      };
  @override
  Future<Map<String, dynamic>> saveEasy(
      Map<String, dynamic> context, String viewId, Map<String, dynamic> design,
      {CancelToken? cancelToken}) async {
    views.add(viewId);
    documents.add(design);
    return {'id': 'ec_00000000-0000-4000-8000-000000000000', 'revision': 1};
  }
}

void main() {
  final bytes = Uint8List(32);
  test(
      'native original checkout needs only context and the matching photo, without any editor or render event',
      () async {
    final repo = OriginalRepository(), lines = <CartLine>[];
    final session = PodSession(
        repository: repo,
        product: product,
        variantId: 'sku',
        quantity: 3,
        addToCart: (line, _) async {
          lines.add(line);
          return true;
        });
    expect(session.hasOriginalPreview, false);
    await session.prepare();
    final original = jsonEncode(session.context);
    expect(session.hasOriginalPreview, true);
    await session.saveOriginal(
        viewId: 'back',
        unchanged: () => true,
        readPreview: (url) async {
          expect(url, '/back');
          return (bytes: bytes, mime: 'image/png');
        });
    expect(repo.views, ['back']);
    expect(repo.documents.single['front'], {
      'label': 'Front',
      'objects': [
        {
          'id': 'title',
          'type': 'i-text',
          'text': 'Original',
          'left': 23,
          'fontFamily': 'Family',
          'customConfig': {'syncKey': 'title'}
        }
      ]
    });
    expect(jsonEncode(session.context), original,
        reason: 'Frozen context stays unchanged');
    expect(lines.single.personalizationMode, 'easy_customize');
    expect(lines.single.variantId, 'sku');
    expect(lines.single.quantity, 3);
    expect(repo.previews, [1]);
  });

  test('an edit while the original photo is downloading prevents all writes',
      () async {
    final repo = OriginalRepository(),
        image = Completer<({Uint8List bytes, String mime})>();
    var unedited = true;
    final session = PodSession(
        repository: repo,
        product: product,
        variantId: 'sku',
        quantity: 1,
        addToCart: (_, __) async => fail('Must not add'));
    await session.prepare();
    final save = session.saveOriginal(
        unchanged: () => unedited, readPreview: (_) => image.future);
    final failure = expectLater(
        save,
        throwsA(isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiFailureKind.conflict)));
    unedited = false;
    image.complete((bytes: bytes, mime: 'image/png'));
    await failure;
    expect(repo.documents, isEmpty);
    expect(repo.previews, isEmpty);
  });

  test('unmatched current views use a real original with its own view ID',
      () async {
    final repo = OriginalRepository();
    final session = PodSession(
        repository: repo,
        product: product,
        variantId: 'sku',
        quantity: 1,
        addToCart: (_, __) async => true);
    await session.prepare();
    await session.saveOriginal(
        viewId: 'side',
        unchanged: () => true,
        readPreview: (url) async {
          expect(url, '/front');
          return (bytes: bytes, mime: 'image/png');
        });
    expect(repo.views, ['front']);
  });

  test(
      'checkout capability and closed sessions block original checkout before image reads',
      () async {
    final repo = OriginalRepository()..checkout = false;
    final session = PodSession(
        repository: repo,
        product: product,
        variantId: 'sku',
        quantity: 1,
        addToCart: (_, __) async => fail('Must not add'));
    await session.prepare();
    expect(session.hasOriginalPreview, false);
    await expectLater(
        session.saveOriginal(
            unchanged: () => true,
            readPreview: (_) async => fail('Must not download')),
        throwsA(isA<ApiException>()));
    repo.checkout = true;
    await session.prepare();
    session.close();
    expect(session.hasOriginalPreview, false);
  });

  test('malformed frozen documents cannot silently become an empty design', () {
    expect(
        () => podOriginalDesign({
              'designReference': {
                'design_data': {
                  'front': {'object': '{}'}
                }
              }
            }),
        throwsA(isA<ApiException>()));
  });
}
