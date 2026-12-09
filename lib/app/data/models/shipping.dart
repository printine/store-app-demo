import 'address.dart';

class ShippingCountry {
  const ShippingCountry({required this.code, required this.name});

  final String code;
  final String name;

  static ShippingCountry? tryParse(Object? value) {
    if (value is! Map) return null;
    final code = value['code'];
    final name = value['name'];
    if (code is! String || code.isEmpty || name is! String || name.isEmpty) {
      return null;
    }
    return ShippingCountry(code: code, name: name);
  }
}

class ShippingOption {
  const ShippingOption({
    required this.quoteId,
    required this.id,
    required this.name,
    required this.priceMinor,
    required this.currency,
    required this.minDays,
    required this.maxDays,
  });

  final String quoteId;
  final String id;
  final String name;
  final int priceMinor;
  final String currency;
  final int minDays;
  final int maxDays;

  static ShippingOption? tryParse(Object? value) {
    if (value is! Map) return null;
    final quoteId = value['quoteId'];
    final id = value['id'];
    final name = value['name'];
    final price = value['priceCents'];
    final currency = value['currency'];
    final minDays = value['minDays'];
    final maxDays = value['maxDays'];
    if (quoteId is! String ||
        quoteId.isEmpty ||
        id is! String ||
        id.isEmpty ||
        name is! String ||
        name.isEmpty ||
        price is! int ||
        price < 0 ||
        currency is! String ||
        currency.isEmpty ||
        minDays is! int ||
        maxDays is! int) {
      return null;
    }
    return ShippingOption(
      quoteId: quoteId,
      id: id,
      name: name,
      priceMinor: price,
      currency: currency,
      minDays: minDays,
      maxDays: maxDays,
    );
  }
}

class ShippingQuotes {
  const ShippingQuotes({
    required this.options,
    required this.subtotalMinor,
    required this.currency,
  });

  final List<ShippingOption> options;
  final int subtotalMinor;
  final String currency;

  ShippingOption? get cheapest => options.isEmpty ? null : options.first;

  static ShippingQuotes? tryParse(Object? value) {
    if (value is! Map) return null;
    final rawOptions = value['options'];
    final subtotal = value['subtotalCents'];
    final currency = value['currency'];
    if (rawOptions is! List ||
        subtotal is! int ||
        subtotal < 0 ||
        currency is! String ||
        currency.isEmpty) {
      return null;
    }
    final options = <ShippingOption>[];
    for (final raw in rawOptions) {
      final parsed = ShippingOption.tryParse(raw);
      if (parsed != null) options.add(parsed);
    }
    if (rawOptions.isNotEmpty && options.isEmpty) return null;
    return ShippingQuotes(
      options: List.unmodifiable(options),
      subtotalMinor: subtotal,
      currency: currency,
    );
  }
}

class ShippingSelection {
  const ShippingSelection({
    required this.optionId,
    required this.name,
    required this.subtotalMinor,
    required this.shippingMinor,
    required this.totalMinor,
    required this.currency,
    required this.minDays,
    required this.maxDays,
  });

  final String optionId;
  final String name;
  final int subtotalMinor;
  final int shippingMinor;
  final int totalMinor;
  final String currency;
  final int minDays;
  final int maxDays;

  static ShippingSelection? tryParse(Object? value) {
    if (value is! Map) return null;
    final optionId = value['optionId'];
    final name = value['name'];
    final subtotal = value['subtotalCents'];
    final shipping = value['shippingCents'];
    final total = value['totalCents'];
    final currency = value['currency'];
    final minDays = value['minDays'];
    final maxDays = value['maxDays'];
    if (optionId is! String ||
        optionId.isEmpty ||
        name is! String ||
        name.isEmpty ||
        subtotal is! int ||
        shipping is! int ||
        total is! int ||
        currency is! String ||
        currency.isEmpty ||
        minDays is! int ||
        maxDays is! int) {
      return null;
    }
    return ShippingSelection(
      optionId: optionId,
      name: name,
      subtotalMinor: subtotal,
      shippingMinor: shipping,
      totalMinor: total,
      currency: currency,
      minDays: minDays,
      maxDays: maxDays,
    );
  }
}

Map<String, Object?> shippingDestinationJson(Address address) {
  return {
    'countryCode': address.country,
    'state': address.state,
    'postal': address.postal,
  };
}
