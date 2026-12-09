import 'address.dart';
import 'cart_line.dart';
import 'payment_return.dart';

class OrderItem {
  const OrderItem({
    required this.title,
    required this.variant,
    required this.quantity,
    required this.unitPriceMinor,
    required this.previewLabel,
    this.personalizationMode,
    this.imageUrl,
    this.previewUrl,
  });

  final String title;
  final String variant;
  final int quantity;
  final int unitPriceMinor;
  final String previewLabel;
  final String? personalizationMode;
  final String? imageUrl;
  final String? previewUrl;

  int get lineTotalMinor => unitPriceMinor * quantity;

  static OrderItem? tryParse(Object? value,
      {String? Function(Object?)? resolveImage}) {
    if (value is! Map) return null;
    final title = value['title'];
    final quantity = value['quantity'];
    final unitPrice = _dollarsToMinor(value['unitPrice']);
    if (title is! String ||
        title.isEmpty ||
        quantity is! int ||
        quantity < 1 ||
        unitPrice == null) {
      return null;
    }
    final variant = value['variant'];
    final previewLabel = value['previewLabel'];
    final mode = value['personalizationMode'];
    final image = value['imageUrl'];
    final preview = value['previewUrl'];
    return OrderItem(
      title: title,
      variant: variant is String ? variant : '',
      quantity: quantity,
      unitPriceMinor: unitPrice,
      previewLabel: previewLabel is String ? previewLabel : '',
      personalizationMode: mode is String ? mode : null,
      imageUrl: resolveImage != null
          ? resolveImage(image)
          : image is String && image.trim().isNotEmpty
              ? image.trim()
              : null,
      previewUrl: preview is String && preview.trim().isNotEmpty
          ? preview.trim()
          : null,
    );
  }
}

class OrderTracking {
  const OrderTracking({required this.carrier, required this.number});

  final String carrier;
  final String number;

  static OrderTracking? tryParse(Object? value) {
    if (value is! Map) return null;
    final carrier = value['carrier'];
    final number = value['number'];
    if (carrier is! String || number is! String) return null;
    return OrderTracking(carrier: carrier, number: number);
  }
}

class OrderFulfillment {
  const OrderFulfillment({
    required this.id,
    required this.provider,
    required this.status,
    required this.tracking,
  });

  final String id;
  final String provider;
  final String status;
  final List<OrderTracking> tracking;

  static OrderFulfillment? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final provider = value['provider'];
    final status = value['status'];
    if (id is! String || provider is! String || status is! String) {
      return null;
    }
    final tracking = <OrderTracking>[];
    final rawTracking = value['tracking'];
    if (rawTracking is List) {
      for (final entry in rawTracking) {
        final parsed = OrderTracking.tryParse(entry);
        if (parsed != null) tracking.add(parsed);
      }
    }
    return OrderFulfillment(
      id: id,
      provider: provider,
      status: status,
      tracking: List.unmodifiable(tracking),
    );
  }
}

class OrderTimelineEntry {
  const OrderTimelineEntry({required this.title, required this.detail});

  final String title;
  final String detail;

  static OrderTimelineEntry? tryParse(Object? value) {
    if (value is! Map) return null;
    final title = value['title'];
    if (title is! String || title.isEmpty) return null;
    final detail = value['detail'];
    return OrderTimelineEntry(
      title: title,
      detail: detail is String ? detail : '',
    );
  }
}

enum OrderPaymentStatus {
  notRequired,
  pending,
  paid,
  expired,
  unknown;

  static OrderPaymentStatus parse(Object? value) => switch (value) {
        null || 'not_required' => notRequired,
        'pending' => pending,
        'paid' => paid,
        'expired' => expired,
        _ => unknown,
      };
}

class StoreOrder {
  const StoreOrder({
    required this.orderNo,
    required this.email,
    required this.date,
    required this.status,
    required this.shippingMethod,
    required this.items,
    required this.subtotalMinor,
    required this.shippingMinor,
    required this.totalMinor,
    required this.address,
    required this.fulfillments,
    required this.timeline,
    this.paymentStatus = OrderPaymentStatus.notRequired,
  });

  final String orderNo;
  final String email;
  final String date;
  final String status;
  final String shippingMethod;
  final List<OrderItem> items;
  final int subtotalMinor;
  final int shippingMinor;
  final int totalMinor;
  final Address address;
  final List<OrderFulfillment> fulfillments;
  final List<OrderTimelineEntry> timeline;
  final OrderPaymentStatus paymentStatus;

  int get itemCount => items.fold(0, (total, item) => total + item.quantity);

  bool get hasTracking =>
      fulfillments.any((fulfillment) => fulfillment.tracking.isNotEmpty);

  static StoreOrder? tryParse(Object? value,
      {String? Function(Object?)? resolveImage}) {
    if (value is! Map) return null;
    final orderNo = value['orderNo'];
    final email = value['email'];
    final subtotal = _dollarsToMinor(value['subtotal']);
    final shipping = _dollarsToMinor(value['shipping']);
    final total = _dollarsToMinor(value['total']);
    final address = Address.tryParse(value['address']);
    if (orderNo is! String ||
        orderNo.isEmpty ||
        email is! String ||
        email.isEmpty ||
        subtotal == null ||
        shipping == null ||
        total == null ||
        address == null) {
      return null;
    }

    final items = <OrderItem>[];
    final rawItems = value['items'];
    if (rawItems is List) {
      for (final raw in rawItems) {
        final parsed = OrderItem.tryParse(raw, resolveImage: resolveImage);
        if (parsed != null) items.add(parsed);
      }
    }

    final fulfillments = <OrderFulfillment>[];
    final rawFulfillments = value['fulfillments'];
    if (rawFulfillments is List) {
      for (final raw in rawFulfillments) {
        final parsed = OrderFulfillment.tryParse(raw);
        if (parsed != null) fulfillments.add(parsed);
      }
    }

    final timeline = <OrderTimelineEntry>[];
    final rawTimeline = value['timeline'];
    if (rawTimeline is List) {
      for (final raw in rawTimeline) {
        final parsed = OrderTimelineEntry.tryParse(raw);
        if (parsed != null) timeline.add(parsed);
      }
    }

    final date = value['date'];
    final status = value['status'];
    final shippingMethod = value['shippingMethod'];
    return StoreOrder(
      orderNo: orderNo,
      email: email,
      date: date is String ? date : '',
      status: status is String ? status : '',
      shippingMethod: shippingMethod is String ? shippingMethod : '',
      items: List.unmodifiable(items),
      subtotalMinor: subtotal,
      shippingMinor: shipping,
      totalMinor: total,
      address: address,
      fulfillments: List.unmodifiable(fulfillments),
      timeline: List.unmodifiable(timeline),
      paymentStatus: OrderPaymentStatus.parse(value['paymentStatus']),
    );
  }
}

class CheckoutRequest {
  const CheckoutRequest({
    required this.cart,
    required this.quoteId,
    required this.email,
    required this.address,
    required this.idempotencyKey,
    required this.accessToken,
    this.paymentReturnState,
  });

  final List<CartLine> cart;
  final String quoteId;
  final String email;
  final Address address;
  final String idempotencyKey;
  final String accessToken;
  final String? paymentReturnState;

  Map<String, Object?> toJson() {
    return {
      'cart': cart.map((line) => line.toApiJson()).toList(growable: false),
      'quoteId': quoteId,
      'email': email,
      'address': address.toJson(),
      'idempotencyKey': idempotencyKey,
      'accessToken': accessToken,
      if (paymentReturnState != null)
        'paymentReturn': {'version': 1, 'state': paymentReturnState},
    };
  }
}

class OrderCreated {
  const OrderCreated(
      {required this.order,
      required this.accessToken,
      this.checkoutUrl,
      this.checkoutSessionId,
      this.checkoutReturnState});

  final StoreOrder order;
  final String accessToken;
  final Uri? checkoutUrl;
  final String? checkoutSessionId;
  final String? checkoutReturnState;

  static OrderCreated? tryParse(Object? value,
      {String? Function(Object?)? resolveImage}) {
    if (value is! Map) return null;
    final order =
        StoreOrder.tryParse(value['order'], resolveImage: resolveImage);
    final token = value['accessToken'];
    if (order == null || token is! String || token.isEmpty) return null;
    final rawUrl = value['checkoutUrl'];
    final sessionId = value['checkoutSessionId'];
    final returnState = value['checkoutReturnState'];
    if (sessionId != null && !validCheckoutSessionId(sessionId) ||
        returnState != null &&
            (!validPaymentReturnState(returnState) || sessionId == null))
      return null;
    final checkoutUrl = rawUrl is String ? safeStripeCheckoutUrl(rawUrl) : null;
    if (rawUrl != null && checkoutUrl == null ||
        order.paymentStatus == OrderPaymentStatus.pending &&
            checkoutUrl == null ||
        order.paymentStatus == OrderPaymentStatus.unknown) return null;
    return OrderCreated(
        order: order,
        accessToken: token,
        checkoutUrl: checkoutUrl,
        checkoutSessionId: sessionId as String?,
        checkoutReturnState: returnState as String?);
  }
}

/// Only the hosted payment URL leaves the app; account/guest credentials do not.
Uri? safeStripeCheckoutUrl(String value) {
  if (value.length > 2800) return null;
  final uri = Uri.tryParse(value);
  return uri != null &&
          uri.scheme == 'https' &&
          uri.host == 'checkout.stripe.com' &&
          uri.userInfo.isEmpty &&
          (!uri.hasPort || uri.port == 443) &&
          uri.path.isNotEmpty &&
          uri.path != '/'
      ? uri
      : null;
}

int? _dollarsToMinor(Object? value) {
  if (value is! num || !value.isFinite) return null;
  final cents = (value * 100).round();
  if (cents < 0 || cents > 9007199254740991) return null;
  return cents;
}
