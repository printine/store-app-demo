import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/data/models/address.dart';
import 'package:printine/app/data/models/cart_line.dart';
import 'package:printine/app/data/models/customer.dart';
import 'package:printine/app/data/models/shipping.dart';
import 'package:printine/app/data/models/store_order.dart';
import 'package:printine/app/data/repositories/account_repository.dart';
import 'package:printine/app/data/repositories/address_repository.dart';
import 'package:printine/app/data/repositories/cart_repository.dart';
import 'package:printine/app/data/repositories/order_repository.dart';
import 'package:printine/app/data/repositories/shipping_repository.dart';

const testCustomer = Customer(
  id: 'cus_test',
  firstName: 'Alex',
  lastName: 'Morgan',
  email: 'alex@example.com',
  phone: '+1 202 555 0142',
  location: 'Portland',
);

class FakeAccountRepository implements AccountRepository {
  FakeAccountRepository({this.authenticated = false});

  bool authenticated;
  Customer customer = testCustomer;

  @override
  Future<Customer> fetchMe() async {
    if (!authenticated) {
      throw const ApiException(ApiFailureKind.unauthorized, statusCode: 401);
    }
    return customer;
  }

  @override
  Future<Customer> login({
    required String email,
    required String password,
  }) async {
    authenticated = true;
    return customer;
  }

  @override
  Future<Customer> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    authenticated = true;
    customer = Customer(
      id: customer.id,
      firstName: firstName,
      lastName: lastName,
      email: email,
      phone: customer.phone,
      location: customer.location,
    );
    return customer;
  }

  @override
  Future<void> logout() async {
    authenticated = false;
  }

  @override
  Future<void> deleteAccount(
      {required String email, String? currentPassword}) async {
    authenticated = false;
  }

  @override
  Future<Customer> updateProfile({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
  }) async {
    customer = Customer(
      id: customer.id,
      firstName: firstName,
      lastName: lastName,
      email: email,
      phone: phone,
      location: customer.location,
    );
    return customer;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    authenticated = false;
  }
}

class FakeCartRepository implements CartRepository {
  FakeCartRepository({List<CartLine>? lines}) : lines = [...?lines];

  final List<CartLine> lines;

  @override
  Future<List<CartLine>> fetch() async => List.unmodifiable(lines);

  @override
  Future<List<CartLine>> add(
    CartLine line, {
    required String mutationId,
    bool incrementExisting = true,
  }) async {
    final existing = lines.indexWhere((item) => item.lineKey == line.lineKey);
    if (existing >= 0) {
      lines[existing] = lines[existing].copyWith(
        quantity: incrementExisting
            ? (lines[existing].quantity + line.quantity).clamp(1, 99)
            : line.quantity,
      );
    } else {
      lines.add(line.copyWith(id: line.id.isEmpty ? 'li_fake' : line.id));
    }
    return fetch();
  }

  @override
  Future<List<CartLine>> setQuantity(
    String itemId,
    int quantity, {
    required String mutationId,
  }) async {
    final index = lines.indexWhere((item) => item.id == itemId);
    if (index >= 0) lines[index] = lines[index].copyWith(quantity: quantity);
    return fetch();
  }

  @override
  Future<List<CartLine>> remove(
    String itemId, {
    required String mutationId,
  }) async {
    lines.removeWhere((item) => item.id == itemId);
    return fetch();
  }

  @override
  Future<List<CartLine>> clear({required String mutationId}) async {
    lines.clear();
    return fetch();
  }

  @override
  Future<List<CartLine>> merge(
    List<CartLine> guestLines, {
    required String mutationId,
  }) async {
    for (final line in guestLines) {
      if (!lines.any((item) => item.lineKey == line.lineKey)) {
        lines.add(line.copyWith(id: 'li_fake'));
      }
    }
    return fetch();
  }
}

class FakeAddressRepository implements AddressRepository {
  FakeAddressRepository({List<Address>? addresses})
      : addresses = [...?addresses];

  final List<Address> addresses;

  /// Number of list reads, so tests can assert the list is not refetched when
  /// nothing changed.
  int fetchCount = 0;

  @override
  Future<List<Address>> fetchAll() async {
    fetchCount++;
    return List.unmodifiable(addresses);
  }

  @override
  Future<Address> create(Address address, {bool isDefault = false}) async {
    final saved = address.copyWith(
      id: 'adr_${addresses.length + 1}',
      isDefault: isDefault || addresses.isEmpty,
    );
    if (saved.isDefault) {
      for (var i = 0; i < addresses.length; i++) {
        addresses[i] = addresses[i].copyWith(isDefault: false);
      }
    }
    addresses.add(saved);
    return saved;
  }

  @override
  Future<Address> update(
    String id,
    Address address, {
    bool? isDefault,
  }) async {
    final index = addresses.indexWhere((item) => item.id == id);
    final saved = address.copyWith(
      id: id,
      isDefault: isDefault ?? address.isDefault,
    );
    if (index >= 0) addresses[index] = saved;
    return saved;
  }

  @override
  Future<void> delete(String id) async {
    addresses.removeWhere((item) => item.id == id);
  }
}

class FakeShippingRepository implements ShippingRepository {
  FakeShippingRepository({
    this.countries = const [
      ShippingCountry(code: 'US', name: 'United States'),
    ],
  });

  final List<ShippingCountry> countries;

  @override
  Future<List<ShippingCountry>> fetchCountries() async => countries;

  @override
  Future<ShippingQuotes> createQuotes({
    required List<CartLine> cart,
    required Address destination,
  }) async {
    return const ShippingQuotes(
      options: [
        ShippingOption(
          quoteId: 'shipq_fake',
          id: 'standard',
          name: 'Standard delivery',
          priceMinor: 600,
          currency: 'USD',
          minDays: 5,
          maxDays: 8,
        ),
      ],
      subtotalMinor: 1800,
      currency: 'USD',
    );
  }

  @override
  Future<ShippingSelection> validate({
    required String quoteId,
    required List<CartLine> cart,
    required Address destination,
  }) async {
    return const ShippingSelection(
      optionId: 'standard',
      name: 'Standard delivery',
      subtotalMinor: 1800,
      shippingMinor: 600,
      totalMinor: 2400,
      currency: 'USD',
      minDays: 5,
      maxDays: 8,
    );
  }
}

class FakeOrderRepository implements OrderRepository {
  FakeOrderRepository({List<StoreOrder>? orders}) : orders = [...?orders];

  final List<StoreOrder> orders;

  @override
  Future<List<StoreOrder>> fetchAccountOrders() async =>
      List.unmodifiable(orders);

  @override
  Future<StoreOrder> fetchOrder(
    String orderNo, {
    String? accessToken,
  }) async {
    for (final order in orders) {
      if (order.orderNo == orderNo) return order;
    }
    throw const ApiException(ApiFailureKind.notFound, statusCode: 404);
  }

  @override
  Future<StoreOrder> claimOrder({
    required String orderNo,
    required String accessToken,
  }) {
    return fetchOrder(orderNo, accessToken: accessToken);
  }

  @override
  Future<OrderCreated> createOrder(CheckoutRequest request) async {
    final quantity = request.cart.fold<int>(
      0,
      (total, line) => total + line.quantity,
    );
    final subtotal = 1800 * quantity;
    final order = StoreOrder(
      orderNo: 'P12345678',
      email: request.email,
      date: 'Oct 22, 2026',
      status: 'Order confirmed',
      shippingMethod: 'Standard delivery',
      items: [
        OrderItem(
          title: 'Everyday Canvas Tote',
          variant: 'Default',
          quantity: quantity,
          unitPriceMinor: 1800,
          previewLabel: 'Ready to buy',
        ),
      ],
      subtotalMinor: subtotal,
      shippingMinor: 600,
      totalMinor: subtotal + 600,
      address: request.address,
      fulfillments: const [],
      timeline: const [
        OrderTimelineEntry(
          title: 'Demo order created',
          detail: 'Order saved for this shop.',
        ),
      ],
    );
    orders.insert(0, order);
    return OrderCreated(order: order, accessToken: request.accessToken);
  }
}
