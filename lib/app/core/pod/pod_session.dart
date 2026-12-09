import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../data/models/cart_line.dart';
import '../../data/models/product_summary.dart';
import '../network/api_exception.dart';
import '../utils/ids.dart';
import 'pod_repository.dart';
import 'pod_gallery.dart';

/// Keeps the last acknowledged document revision across preview/cart failures.
/// An uncertain document write requires reopening, rather than overwriting.
class PodSession {
  PodSession(
      {required this.repository,
      required this.product,
      required this.variantId,
      required this.quantity,
      required this.addToCart,
      this.locale = 'en-US',
      this.draftId});
  final PodRepository repository;
  final ProductSummary product;
  final String variantId;
  final int quantity;
  final String locale;
  final String? draftId;
  final Future<bool> Function(CartLine, String) addToCart;
  final cancelToken = CancelToken();
  Map<String, dynamic>? context;
  Map<String, dynamic>? _draft;
  Map<String, dynamic>? _saved;
  String? _savedDocument;
  String? _mutationId;
  bool _uncertain = false;
  bool _closed = false;
  bool _saving = false;
  String _preparationStage = 'draft';
  String get preparationStage => _preparationStage;
  bool get easy => product.mode == ProductMode.easyCustomize;
  bool get requiresReopen => _uncertain;

  bool get hasOriginalPreview =>
      easy &&
      !_closed &&
      context != null &&
      (context!['capabilities'] as Map?)?['checkout'] != false &&
      podOriginalGallery(product, context!).isNotEmpty;

  Future<void> saveOriginal(
      {String? viewId,
      required bool Function() unchanged,
      required Future<({Uint8List bytes, String mime})> Function(String url)
          readPreview}) async {
    if (!hasOriginalPreview || !unchanged())
      throw const ApiException(ApiFailureKind.conflict);
    final gallery = podOriginalGallery(product, context!);
    final selected = gallery.firstWhere((image) => image['viewId'] == viewId,
        orElse: () => gallery.first);
    final design = podOriginalDesign(context!);
    final image = await readPreview(selected['previewUrl'] as String);
    // A delayed image read must never save an original after an edit or SKU /
    // account change. The same session owns ordinary retry/mutation handling.
    if (_closed || !unchanged())
      throw const ApiException(ApiFailureKind.conflict);
    await save({'designData': design, 'viewId': selected['viewId']},
        image.bytes, image.mime);
  }

  Future<Map<String, dynamic>> prepare({String? modelVariantId}) async {
    if (!easy) {
      _preparationStage = 'draft';
      _draft = await repository.draft(product.id, variantId,
          draftId: draftId, cancelToken: cancelToken);
    }
    _preparationStage = 'context';
    context = await repository.context(product.id, variantId,
        draftId: _draft?['id'],
        modelVariantId: modelVariantId,
        cancelToken: cancelToken);
    if (easy != (context!['mode'] == 'easy_customize')) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return {
      'schemaVersion': 1,
      'sdkVersion': '0.1.19',
      'mode': easy ? 'easy_customize' : 'full_custom',
      'locale': locale,
      'variantId': variantId,
      'context': context,
      if (easy) 'galleryImages': podOriginalGallery(product, context!),
      if (_draft != null) 'draft': _draft
    };
  }

  Future<void> save(
      Map<String, dynamic> input, Uint8List preview, String mime) async {
    if (_closed || _saving || _uncertain || context == null) {
      throw const ApiException(ApiFailureKind.conflict);
    }
    _saving = true;
    try {
      final design = input['designData'];
      if (design is! Map<String, dynamic>) {
        throw const ApiException(ApiFailureKind.invalidResponse);
      }
      final document = jsonEncode({
        'design': design,
        'background': input['backgroundCustomized'],
        'partiallyCustomized': input['isPartiallyCustomized'],
        'viewId': input['viewId']
      });
      if (_savedDocument != document) {
        try {
          _saved = easy
              ? await repository.saveEasy(
                  context!, input['viewId'] as String, design,
                  cancelToken: cancelToken)
              : await repository.saveDraft(
                  _draft!['id'], _draft!['revision'], variantId, design,
                  background: input['backgroundCustomized'],
                  partiallyCustomized: input['isPartiallyCustomized'],
                  cancelToken: cancelToken);
        } on ApiException catch (error) {
          if (!easy &&
              const [
                ApiFailureKind.network,
                ApiFailureKind.timeout,
                ApiFailureKind.unknown,
                ApiFailureKind.server,
                ApiFailureKind.invalidResponse
              ].contains(error.kind)) _uncertain = true;
          rethrow;
        }
        if (_closed) throw const ApiException(ApiFailureKind.cancelled);
        if (!easy) _draft = {..._draft!, 'revision': _saved!['revision']};
        _savedDocument = document;
        _mutationId = newCartMutationId();
      }
      final saved = _saved!;
      final url = await repository.savePreview(
          saved['id'], saved['revision'], preview, mime,
          easy: easy, cancelToken: cancelToken);
      if (_closed) throw const ApiException(ApiFailureKind.cancelled);
      final line = CartLine(
          id: 'guest_${saved['id']}',
          productId: product.id,
          variantId: variantId,
          quantity: quantity,
          personalizationMode: easy ? 'easy_customize' : 'full_custom',
          designSessionId: saved['id'],
          designReference: '${saved['revision']}',
          previewUrl: url,
          specificationTitle: saved['specificationTitle']);
      if (!await addToCart(line, _mutationId!)) {
        throw const ApiException(ApiFailureKind.network);
      }
    } finally {
      _saving = false;
    }
  }

  void close() {
    _closed = true;
    cancelToken.cancel();
  }
}
