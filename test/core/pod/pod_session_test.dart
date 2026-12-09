import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/config/app_config.dart';
import 'package:printine/app/core/network/api_client.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/pod/pod_repository.dart';
import 'package:printine/app/core/pod/pod_session.dart';
import 'package:printine/app/data/models/cart_line.dart';
import 'package:printine/app/data/models/product_summary.dart';

const id = 'cd_00000000-0000-4000-8000-000000000000';

class Repository extends PodRepository {
  Repository()
      : super(ApiClient(
            config: AppConfig(apiOrigin: Uri.parse('https://shop.test'))));
  final writes = <int>[];
  final previews = <int>[];
  String? contextDraft;
  bool previewFails = false, writeUncertain = false;
  @override
  Future<Map<String, dynamic>> draft(String productId, String variantId,
          {String? draftId, CancelToken? cancelToken}) async =>
      {
        'id': id,
        'revision': 7,
        'designReference': {'design_data': {}}
      };
  @override
  Future<Map<String, dynamic>> context(String productId, String variantId,
      {String? draftId,
      String? modelVariantId,
      CancelToken? cancelToken}) async {
    contextDraft = draftId;
    return {'basePlate': {}, 'modelId': 'frozen'};
  }

  @override
  Future<Map<String, dynamic>> saveDraft(
      String id, int revision, String variantId, Map<String, dynamic> design,
      {Object? background,
      Object? partiallyCustomized,
      CancelToken? cancelToken}) async {
    writes.add(revision);
    if (writeUncertain) throw const ApiException(ApiFailureKind.timeout);
    return {'id': id, 'revision': revision + 1};
  }

  @override
  Future<String> savePreview(
      String id, int revision, Uint8List bytes, String mimeType,
      {required bool easy, CancelToken? cancelToken}) async {
    previews.add(revision);
    if (previewFails) throw const ApiException(ApiFailureKind.network);
    return '/api/store/customizations/$id/preview?revision=$revision';
  }
}

const product = ProductSummary(
    id: 'p',
    slug: 'p',
    title: 'Product',
    imageUrl: null,
    mode: ProductMode.fullCustom,
    variants: [
      ProductVariantSummary(id: 'sku', title: 'One', priceCents: 1000)
    ]);

void main() {
  final preview = Uint8List(32);
  Map<String, dynamic> input(String text) => {
        'designData': {
          'front': {
            'objects': [
              {'text': text}
            ]
          }
        }
      };
  test('frozen draft context is loaded before editing a restored design',
      () async {
    final repo = Repository();
    final session = PodSession(
        repository: repo,
        product: product,
        variantId: 'sku',
        quantity: 2,
        addToCart: (_, __) async => true);
    await session.prepare();
    expect(repo.contextDraft, id);
  });
  test(
      'preview failure never adds a cart line, retry reuses the saved revision',
      () async {
    final repo = Repository()..previewFails = true;
    final lines = <CartLine>[];
    final session = PodSession(
        repository: repo,
        product: product,
        variantId: 'sku',
        quantity: 2,
        addToCart: (line, _) async {
          lines.add(line);
          return true;
        });
    await session.prepare();
    await expectLater(session.save(input('Hello'), preview, 'image/png'),
        throwsA(isA<ApiException>()));
    expect(lines, isEmpty);
    repo.previewFails = false;
    await session.save(input('Hello'), preview, 'image/png');
    expect(repo.writes, [7]);
    expect(repo.previews, [8, 8]);
    expect(lines.single.designReference, '8');
    expect(lines.single.quantity, 2);
  });
  test(
      'cart retry reuses its mutation identity; a new edit uses the next revision',
      () async {
    final repo = Repository(), mutations = <String>[];
    var succeed = false;
    final session = PodSession(
        repository: repo,
        product: product,
        variantId: 'sku',
        quantity: 1,
        addToCart: (_, mutation) async {
          mutations.add(mutation);
          return succeed;
        });
    await session.prepare();
    await expectLater(session.save(input('First'), preview, 'image/png'),
        throwsA(isA<ApiException>()));
    succeed = true;
    await session.save(input('First'), preview, 'image/png');
    expect(mutations[0], mutations[1]);
    await session.save(input('Second'), preview, 'image/png');
    expect(repo.writes, [7, 8]);
    expect(mutations.last, isNot(mutations.first));
  });
  test('uncertain design write cannot be blindly replayed or added to cart',
      () async {
    final repo = Repository()..writeUncertain = true;
    var added = false;
    final session = PodSession(
        repository: repo,
        product: product,
        variantId: 'sku',
        quantity: 1,
        addToCart: (_, __) async {
          added = true;
          return true;
        });
    await session.prepare();
    expect(session.requiresReopen, isFalse);
    await expectLater(session.save(input('First'), preview, 'image/png'),
        throwsA(isA<ApiException>()));
    expect(session.requiresReopen, isTrue);
    await expectLater(
        session.save(input('First'), preview, 'image/png'),
        throwsA(isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiFailureKind.conflict)));
    expect(repo.writes, [7]);
    expect(added, isFalse);
  });
  test('disposed sessions cannot save or add a design', () async {
    final repo = Repository();
    final session = PodSession(
        repository: repo,
        product: product,
        variantId: 'sku',
        quantity: 1,
        addToCart: (_, __) async => true);
    await session.prepare();
    session.close();
    await expectLater(session.save(input('x'), preview, 'image/png'),
        throwsA(isA<ApiException>()));
    expect(repo.writes, isEmpty);
  });
}
