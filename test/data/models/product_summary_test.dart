import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/data/models/product_summary.dart';

void main() {
  group('ProductVariantSummary.tryParse', () {
    ProductVariantSummary? parse(Object? price) {
      return ProductVariantSummary.tryParse({
        'id': 'var_1',
        'title': 'Default',
        'priceCents': price,
      });
    }

    test('accepts zero and ordinary non-negative integer cents', () {
      expect(parse(0)?.priceCents, 0);
      expect(parse(1)?.priceCents, 1);
      expect(parse(1800)?.priceCents, 1800);
      expect(parse(maxSafePriceCents)?.priceCents, maxSafePriceCents);
    });

    test('rejects fractional, negative and out-of-range prices', () {
      expect(parse(12.9), isNull);
      expect(parse(12.0), isNull);
      expect(parse(-1), isNull);
      expect(parse(maxSafePriceCents + 1), isNull);
      expect(parse(-0.5), isNull);
    });

    test('rejects NaN, infinity and non-numeric values', () {
      expect(parse(double.nan), isNull);
      expect(parse(double.infinity), isNull);
      expect(parse(double.negativeInfinity), isNull);
      expect(parse('1800'), isNull);
      expect(parse(null), isNull);
      expect(parse(true), isNull);
    });

    test('keeps id validation and optional title behaviour', () {
      expect(
        ProductVariantSummary.tryParse({
          'id': '',
          'priceCents': 100,
        }),
        isNull,
      );
      expect(
        ProductVariantSummary.tryParse({
          'id': 'var_1',
          'priceCents': 100,
        })?.title,
        '',
      );
    });
  });

  group('ProductSummary price handling', () {
    ProductSummary? parse(List<Object?> variants) {
      return ProductSummary.tryParse(
        {
          'id': 'prd_1',
          'slug': 'product',
          'title': 'Product',
          'variants': variants,
        },
        (_) => null,
      );
    }

    test('uses only strictly valid variants for the minimum price', () {
      final product = parse([
        {'id': 'bad_decimal', 'priceCents': 9.9},
        {'id': 'bad_negative', 'priceCents': -50},
        {'id': 'zero', 'priceCents': 0},
        {'id': 'regular', 'priceCents': 1800},
      ]);

      expect(product, isNotNull);
      expect(
          product!.variants.map((variant) => variant.id), ['zero', 'regular']);
      expect(product.minimumPriceMinor, 0);
    });

    test('does not invent a price when every variant is invalid', () {
      final product = parse([
        {'id': 'fractional', 'priceCents': 12.5},
        {'id': 'negative', 'priceCents': -1},
      ]);

      expect(product, isNotNull);
      expect(product!.variants, isEmpty);
      expect(product.minimumPriceMinor, isNull);
      expect(product.hasVaryingPrices, isFalse);
    });
  });
}
