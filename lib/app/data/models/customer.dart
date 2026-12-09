/// A consumer account as returned by `/api/store/account/*`.
class Customer {
  const Customer({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.location,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String location;

  String get fullName {
    final name = '$firstName $lastName'.trim();
    return name.isEmpty ? email : name;
  }

  /// Stored only inside the encrypted account session, never in preferences.
  Map<String, String> toSessionJson() => {
        'id': id,
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'phone': phone,
        'location': location,
      };

  static Customer? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final email = value['email'];
    if (id is! String || id.isEmpty || email is! String || email.isEmpty) {
      return null;
    }
    String text(Object? raw) => raw is String ? raw.trim() : '';
    return Customer(
      id: id,
      firstName: text(value['firstName']),
      lastName: text(value['lastName']),
      email: email,
      phone: text(value['phone']),
      location: text(value['location']),
    );
  }
}
