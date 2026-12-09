import '../../core/config/api_endpoints.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/cart_line.dart';
import 'cart_repository.dart';

class HttpCartRepository implements CartRepository {
  HttpCartRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<List<CartLine>> fetch() async {
    return _cart(await _apiClient.getJson(ApiEndpoints.accountCart));
  }

  @override
  Future<List<CartLine>> add(
    CartLine line, {
    required String mutationId,
    bool incrementExisting = true,
  }) async {
    return _mutate({
      'action': 'add',
      'mutationId': mutationId,
      'line': line.toApiJson(),
      'incrementExisting': incrementExisting,
    });
  }

  @override
  Future<List<CartLine>> setQuantity(
    String itemId,
    int quantity, {
    required String mutationId,
  }) {
    return _mutate({
      'action': 'set',
      'mutationId': mutationId,
      'itemId': itemId,
      'quantity': quantity,
    });
  }

  @override
  Future<List<CartLine>> remove(
    String itemId, {
    required String mutationId,
  }) {
    return _mutate({
      'action': 'remove',
      'mutationId': mutationId,
      'itemId': itemId,
    });
  }

  @override
  Future<List<CartLine>> clear({required String mutationId}) {
    return _mutate({'action': 'clear', 'mutationId': mutationId});
  }

  @override
  Future<List<CartLine>> merge(
    List<CartLine> lines, {
    required String mutationId,
  }) {
    return _mutate({
      'action': 'merge',
      'mutationId': mutationId,
      'lines': lines.map((line) => line.toApiJson()).toList(growable: false),
    });
  }

  Future<List<CartLine>> _mutate(Map<String, Object?> body) async {
    final json = await _apiClient.postJson(
      ApiEndpoints.accountCart,
      data: body,
    );
    return _cart(json);
  }

  List<CartLine> _cart(Map<String, dynamic> json) {
    final raw = json['cart'];
    if (raw is! List) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    final lines = <CartLine>[];
    for (final entry in raw) {
      final parsed = CartLine.tryParse(entry);
      if (parsed != null) lines.add(parsed);
    }
    if (raw.isNotEmpty && lines.isEmpty) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return List.unmodifiable(lines);
  }
}
