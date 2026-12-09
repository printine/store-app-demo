import '../models/cart_line.dart';

abstract interface class CartRepository {
  Future<List<CartLine>> fetch();

  Future<List<CartLine>> add(
    CartLine line, {
    required String mutationId,
    bool incrementExisting = true,
  });

  Future<List<CartLine>> setQuantity(
    String itemId,
    int quantity, {
    required String mutationId,
  });

  Future<List<CartLine>> remove(
    String itemId, {
    required String mutationId,
  });

  Future<List<CartLine>> clear({required String mutationId});

  Future<List<CartLine>> merge(
    List<CartLine> lines, {
    required String mutationId,
  });
}
