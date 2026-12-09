import '../models/address.dart';
import '../models/cart_line.dart';
import '../models/shipping.dart';

abstract interface class ShippingRepository {
  Future<List<ShippingCountry>> fetchCountries();

  Future<ShippingQuotes> createQuotes({
    required List<CartLine> cart,
    required Address destination,
  });

  Future<ShippingSelection> validate({
    required String quoteId,
    required List<CartLine> cart,
    required Address destination,
  });
}
