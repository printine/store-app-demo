import '../models/address.dart';

abstract interface class AddressRepository {
  Future<List<Address>> fetchAll();

  Future<Address> create(Address address, {bool isDefault = false});

  Future<Address> update(
    String id,
    Address address, {
    bool? isDefault,
  });

  Future<void> delete(String id);
}
