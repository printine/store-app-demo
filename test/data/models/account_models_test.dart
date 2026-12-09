import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/data/models/address.dart';
import 'package:printine/app/data/models/cart_line.dart';
import 'package:printine/app/data/models/customer.dart';
import 'package:printine/app/data/models/shipping.dart';
import 'package:printine/app/data/models/store_order.dart';

void main() {
  test('customer parses public account fields', () {
    final customer = Customer.tryParse({
      'id': 'cus_1',
      'firstName': 'Alex',
      'lastName': 'Morgan',
      'email': 'alex@example.com',
      'phone': '+1 202 555 0142',
      'location': 'Portland',
    });
    expect(customer?.fullName, 'Alex Morgan');
    expect(customer?.email, 'alex@example.com');
  });

  test('address requires the checkout fields and maps the country code', () {
    final address = Address.tryParse({
      'id': 'adr_1',
      'firstName': 'Alex',
      'lastName': 'Morgan',
      'phone': '+1 202 555 0142',
      'country': 'US',
      'address1': '42 Canvas Lane',
      'address2': 'Apt 3B',
      'city': 'Portland',
      'state': 'OR',
      'postal': '97205',
      'isDefault': true,
    });
    expect(address?.isComplete, isTrue);
    expect(address?.isDefault, isTrue);
    expect(address?.cityLine, 'Portland, OR, 97205');
    expect(address?.toJson()['country'], 'US');
  });

  test('cart line preserves design identity for POD cart rows', () {
    final line = CartLine.tryParse({
      'id': 'li_1',
      'productId': 'prd_1',
      'variantId': 'var_1',
      'quantity': 2,
      'personalizationMode': 'easy_customize',
      'designSessionId': 'ec_1',
      'designReference': '1',
    });
    expect(line?.hasDesign, isTrue);
    expect(line?.lineKey, 'd:ec_1');
    expect(line?.toApiJson()['designReference'], '1');
  });

  test('shipping quotes parse cents and options', () {
    final quotes = ShippingQuotes.tryParse({
      'options': [
        {
          'quoteId': 'shipq_1',
          'id': 'standard',
          'name': 'Standard delivery',
          'priceCents': 600,
          'currency': 'USD',
          'minDays': 5,
          'maxDays': 8,
        },
      ],
      'subtotalCents': 1800,
      'currency': 'USD',
    });
    expect(quotes?.subtotalMinor, 1800);
    expect(quotes?.options.single.priceMinor, 600);
  });

  test('order parses dollar amounts into minor units and timeline', () {
    final order = StoreOrder.tryParse({
      'orderNo': 'P12345678',
      'email': 'alex@example.com',
      'date': 'Oct 22, 2026',
      'status': 'Order confirmed',
      'shippingMethod': 'Standard',
      'items': [
        {
          'title': 'Everyday Canvas Tote',
          'variant': 'Default',
          'quantity': 2,
          'unitPrice': 18.0,
          'previewLabel': 'Ready to buy',
        },
      ],
      'subtotal': 36.0,
      'shipping': 6.0,
      'total': 42.0,
      'address': {
        'firstName': 'Alex',
        'lastName': 'Morgan',
        'phone': '555',
        'country': 'United States',
        'address1': '42 Canvas Lane',
        'city': 'Portland',
        'state': 'OR',
        'postal': '97205',
      },
      'timeline': [
        {'title': 'Demo order created', 'detail': 'No payment was taken.'},
      ],
    });
    expect(order?.subtotalMinor, 3600);
    expect(order?.shippingMinor, 600);
    expect(order?.totalMinor, 4200);
    expect(order?.items.single.lineTotalMinor, 3600);
    expect(order?.timeline.single.title, 'Demo order created');
  });
}
