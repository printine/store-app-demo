import 'dart:convert';

import '../../data/models/product_detail.dart';
import '../../data/models/product_summary.dart';
import '../network/api_exception.dart';

/// Normalize the frozen document exactly as the host does, without an SDK edit.
Map<String, dynamic> podOriginalDesign(Map<String, dynamic> context) {
  final raw = (context['designReference'] as Map?)?['design_data'];
  if (raw is! Map || raw.isEmpty)
    throw const ApiException(ApiFailureKind.invalidResponse);
  return raw.map((key, value) {
    if (key is! String || value is! Map)
      throw const ApiException(ApiFailureKind.invalidResponse);
    var state = Map<String, dynamic>.from(value);
    if (state['objects'] is! List && state['object'] is String) {
      final decoded = jsonDecode(state['object'] as String);
      if (decoded is! Map)
        throw const ApiException(ApiFailureKind.invalidResponse);
      state.addAll(Map<String, dynamic>.from(decoded));
    }
    if (state['objects'] is! List)
      throw const ApiException(ApiFailureKind.invalidResponse);
    state.remove('object');
    return MapEntry(key, state);
  });
}

/// Approved product photos are associated with their real manifest view IDs.
/// A cover or another view's photograph must never be saved under a guessed ID.
List<Map<String, dynamic>> podOriginalGallery(
    ProductSummary product, Map<String, dynamic> context) {
  final media = product is ProductDetail ? product.media : <ProductMedia>[];
  return [
    for (final view
        in (context['previewViews'] as List? ?? []).whereType<Map>())
      if (view['viewId'] is String)
        for (final image in media
            .where((image) =>
                !image.isVideo && image.id.endsWith(':${view['viewId']}'))
            .take(1))
          {'viewId': view['viewId'], 'previewUrl': image.url},
  ];
}
