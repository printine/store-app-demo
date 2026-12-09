/// A saved or checkout address.
///
/// The backend stores `country` as an ISO alpha-2 code for address-book rows.
/// Order snapshots may contain a display country name; callers should not
/// assume a code when rendering historical orders.
class Address {
  const Address({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.country,
    required this.address1,
    required this.address2,
    required this.city,
    required this.state,
    required this.postal,
    required this.isDefault,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String phone;
  final String country;
  final String address1;
  final String address2;
  final String city;
  final String state;
  final String postal;
  final bool isDefault;

  bool get isComplete =>
      firstName.trim().isNotEmpty &&
      lastName.trim().isNotEmpty &&
      country.trim().isNotEmpty &&
      address1.trim().isNotEmpty &&
      city.trim().isNotEmpty &&
      postal.trim().isNotEmpty;

  String get recipientName => '$firstName $lastName'.trim();

  String get streetLine {
    final second = address2.trim();
    return second.isEmpty ? address1 : '$address1, $second';
  }

  String get cityLine {
    final parts = [
      city,
      state,
      postal,
    ].where((part) => part.trim().isNotEmpty);
    return parts.join(', ');
  }

  Address copyWith({
    String? id,
    String? firstName,
    String? lastName,
    String? phone,
    String? country,
    String? address1,
    String? address2,
    String? city,
    String? state,
    String? postal,
    bool? isDefault,
  }) {
    return Address(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      phone: phone ?? this.phone,
      country: country ?? this.country,
      address1: address1 ?? this.address1,
      address2: address2 ?? this.address2,
      city: city ?? this.city,
      state: state ?? this.state,
      postal: postal ?? this.postal,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  /// Address-book payload. `id` and `isDefault` are handled by the repository.
  Map<String, Object?> toJson() {
    return {
      'firstName': firstName,
      'lastName': lastName,
      'phone': phone,
      'country': country,
      'address1': address1,
      'address2': address2,
      'city': city,
      'state': state,
      'postal': postal,
    };
  }

  static Address? tryParse(Object? value) {
    if (value is! Map) return null;
    String text(Object? raw) => raw is String ? raw.trim() : '';
    final firstName = text(value['firstName']);
    final lastName = text(value['lastName']);
    final address1 = text(value['address1']);
    final city = text(value['city']);
    final country = text(value['country']);
    final postal = text(value['postal']);
    if (firstName.isEmpty ||
        lastName.isEmpty ||
        address1.isEmpty ||
        city.isEmpty ||
        country.isEmpty ||
        postal.isEmpty) {
      return null;
    }
    return Address(
      id: text(value['id']),
      firstName: firstName,
      lastName: lastName,
      phone: text(value['phone']),
      country: country,
      address1: address1,
      address2: text(value['address2']),
      city: city,
      state: text(value['state']),
      postal: postal,
      isDefault: value['isDefault'] == true,
    );
  }
}
