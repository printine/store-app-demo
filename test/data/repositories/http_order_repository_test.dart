import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/config/app_config.dart';
import 'package:printine/app/core/network/api_client.dart';
import 'package:printine/app/data/repositories/http_order_repository.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.order);
  final Map<String, Object?> order;
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream,
          Future<void>? cancel) async =>
      ResponseBody.fromString(
          jsonEncode({
            'orders': [order],
            'order': order
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType]
          });
  @override
  void close({bool force = false}) {}
}

Map<String, Object?> orderJson(Object? image) => {
      'orderNo': 'P123456',
      'email': 'test@example.com',
      'items': [
        {
          'title': 'The purchased product',
          'variant': 'Natural',
          'quantity': 1,
          'unitPrice': 18,
          'previewLabel': 'Full Custom',
          'imageUrl': image,
          'previewUrl': '/api/store/orders/P123456/items/0/preview',
        }
      ],
      'subtotal': 18,
      'shipping': 6,
      'total': 24,
      'address': {
        'firstName': 'Alex',
        'lastName': 'M',
        'country': 'US',
        'address1': '42 Lane',
        'city': 'Portland',
        'state': 'OR',
        'postal': '97205'
      },
    };

void main() {
  test(
      'order list and detail keep public covers separate from private previews',
      () async {
    for (final entry in <Object?, String?>{
      '/api/store/images/product':
          'https://test.printine.dev/api/store/images/product',
      'https://cdn.example.com/product.webp':
          'https://cdn.example.com/product.webp',
      'http://insecure.example.com/product.webp': null,
      'javascript:alert(1)': null,
      'https://user:secret@example.com/product.webp': null,
      '': null,
      null: null,
    }.entries) {
      final api = ApiClient(
        config: AppConfig(apiOrigin: Uri.parse('https://test.printine.dev')),
        dio: Dio()..httpClientAdapter = _Adapter(orderJson(entry.key)),
      );
      final repository = HttpOrderRepository(api);
      final list = await repository.fetchAccountOrders();
      final detail = await repository.fetchOrder('P123456');
      expect(list.single.items.single.imageUrl, entry.value);
      expect(detail.items.single.imageUrl, entry.value);
      expect(list.single.items.single.previewUrl,
          '/api/store/orders/P123456/items/0/preview');
      expect(detail.items.single.previewUrl,
          '/api/store/orders/P123456/items/0/preview');
      expect(list.single.items.single.title, 'The purchased product');
      expect(list.single.totalMinor, 2400);
    }
  });
}
