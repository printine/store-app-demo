/// A single purchasable line.
///
/// The account endpoint returns only IDs, quantity and optional design
/// references; title, image and price are resolved from the public
/// cart-products summary. Guest lines use a local synthetic [id].
class CartLine {
  const CartLine({
    required this.id,
    required this.productId,
    required this.variantId,
    required this.quantity,
    this.personalizationMode,
    this.designSessionId,
    this.designReference,
    this.specificationTitle,
    this.previewUrl,
    this.guestIdentityId,
  });

  final String id;
  final String productId;
  final String variantId;
  final int quantity;
  final String? personalizationMode;
  final String? designSessionId;
  final String? designReference;
  final String? specificationTitle;
  final String? previewUrl;

  /// Local correlation only; never sent as server authentication.
  final String? guestIdentityId;

  bool get hasDesign => designSessionId != null || designReference != null;

  String get lineKey {
    if (designSessionId != null && designSessionId!.isNotEmpty) {
      return 'd:$designSessionId';
    }
    return 'm:$variantId';
  }

  CartLine copyWith({
    String? id,
    int? quantity,
    String? guestIdentityId,
  }) {
    return CartLine(
      id: id ?? this.id,
      productId: productId,
      variantId: variantId,
      quantity: quantity ?? this.quantity,
      personalizationMode: personalizationMode,
      designSessionId: designSessionId,
      designReference: designReference,
      specificationTitle: specificationTitle,
      previewUrl: previewUrl,
      guestIdentityId: guestIdentityId ?? this.guestIdentityId,
    );
  }

  Map<String, Object?> toApiJson() {
    return {
      'productId': productId,
      'variantId': variantId,
      'quantity': quantity,
      if (personalizationMode != null)
        'personalizationMode': personalizationMode,
      if (designSessionId != null) 'designSessionId': designSessionId,
      if (designReference != null) 'designReference': designReference,
    };
  }

  Map<String, Object?> toStorageJson() {
    return {
      ...toApiJson(),
      'id': id,
      if (specificationTitle != null) 'specificationTitle': specificationTitle,
      if (guestIdentityId != null) 'guestIdentityId': guestIdentityId,
    };
  }

  static CartLine? tryParse(Object? value) {
    if (value is! Map) return null;
    final productId = value['productId'];
    final variantId = value['variantId'];
    final quantity = value['quantity'];
    if (productId is! String ||
        productId.isEmpty ||
        variantId is! String ||
        variantId.isEmpty ||
        quantity is! int ||
        quantity < 1 ||
        quantity > 99) {
      return null;
    }
    final id = value['id'];
    String? optional(Object? raw) {
      if (raw is! String) return null;
      final trimmed = raw.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    return CartLine(
      id: id is String && id.isNotEmpty ? id : 'guest_${productId}_$variantId',
      productId: productId,
      variantId: variantId,
      quantity: quantity,
      personalizationMode: optional(value['personalizationMode']),
      designSessionId: optional(value['designSessionId']),
      designReference: optional(value['designReference']),
      specificationTitle: optional(value['specificationTitle']),
      previewUrl: optional(value['previewUrl']),
      guestIdentityId: optional(value['guestIdentityId']),
    );
  }
}
