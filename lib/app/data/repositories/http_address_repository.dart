import '../../core/config/api_endpoints.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/address.dart';
import 'address_repository.dart';

class HttpAddressRepository implements AddressRepository {
  HttpAddressRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<List<Address>> fetchAll() async {
    final json = await _apiClient.getJson(ApiEndpoints.accountAddresses);
    final raw = json['addresses'];
    if (raw is! List) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    final addresses = <Address>[];
    for (final entry in raw) {
      final parsed = Address.tryParse(entry);
      if (parsed != null) addresses.add(parsed);
    }
    if (raw.isNotEmpty && addresses.isEmpty) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return List.unmodifiable(addresses);
  }

  @override
  Future<Address> create(Address address, {bool isDefault = false}) async {
    final json = await _apiClient.postJson(
      ApiEndpoints.accountAddresses,
      data: {
        ...address.toJson(),
        'isDefault': isDefault,
      },
    );
    return _address(json);
  }

  @override
  Future<Address> update(
    String id,
    Address address, {
    bool? isDefault,
  }) async {
    final json = await _apiClient.patchJson(
      ApiEndpoints.address(id),
      data: {
        ...address.toJson(),
        if (isDefault != null) 'isDefault': isDefault,
      },
    );
    return _address(json);
  }

  @override
  Future<void> delete(String id) async {
    await _apiClient.deleteJson(ApiEndpoints.address(id));
  }

  Address _address(Map<String, dynamic> json) {
    final address = Address.tryParse(json['address']);
    if (address == null) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return address;
  }
}
