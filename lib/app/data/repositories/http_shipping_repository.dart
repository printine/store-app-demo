import '../../core/config/api_endpoints.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/address.dart';
import '../models/cart_line.dart';
import '../models/shipping.dart';
import 'shipping_repository.dart';

class HttpShippingRepository implements ShippingRepository {
  HttpShippingRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<List<ShippingCountry>> fetchCountries() async {
    final json = await _apiClient.getJson(ApiEndpoints.shippingDestinations);
    final raw = json['countries'];
    if (raw is! List) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    final countries = <ShippingCountry>[];
    for (final entry in raw) {
      final parsed = ShippingCountry.tryParse(entry);
      if (parsed != null) countries.add(parsed);
    }
    if (raw.isNotEmpty && countries.isEmpty) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return List.unmodifiable(countries);
  }

  @override
  Future<ShippingQuotes> createQuotes({
    required List<CartLine> cart,
    required Address destination,
  }) async {
    final json = await _apiClient.postJson(
      ApiEndpoints.shippingQuotes,
      data: _quotePayload(cart, destination),
    );
    final parsed = ShippingQuotes.tryParse(json);
    if (parsed == null) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return parsed;
  }

  @override
  Future<ShippingSelection> validate({
    required String quoteId,
    required List<CartLine> cart,
    required Address destination,
  }) async {
    final json = await _apiClient.postJson(
      ApiEndpoints.shippingValidate,
      data: {
        'quoteId': quoteId,
        ..._quotePayload(cart, destination),
      },
    );
    final parsed = ShippingSelection.tryParse(json);
    if (parsed == null) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return parsed;
  }

  Map<String, Object?> _quotePayload(
    List<CartLine> cart,
    Address destination,
  ) {
    return {
      'cart': cart.map((line) => line.toApiJson()).toList(growable: false),
      'destination': shippingDestinationJson(destination),
    };
  }
}
