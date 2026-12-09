import 'dart:convert';

import '../../data/models/customer.dart';
import '../config/api_endpoints.dart';
import '../storage/secure_session_store.dart';
import 'api_exception.dart';

typedef TokenRequest = Future<Map<String, dynamic>> Function(
    String path, Map<String, dynamic> body);

/// One refresh operation per device session. The token pair and account snapshot
/// share one encrypted record. Writes finish before credentials become usable.
class TokenSession {
  TokenSession(this.store);

  final SecureSessionStore store;
  late TokenRequest request;
  void Function()? onInvalidated;
  String? _access;
  DateTime? _accessExpires;
  String? _refresh;
  DateTime? _refreshExpires;
  Customer? _customer;
  String? _durableRecord;
  bool _loaded = false;
  int _generation = 0;
  int get generation => _generation;
  Future<void> _storageTail = Future.value();
  Future<void>? _loading;
  Future<String?>? _refreshing;

  Customer? get cachedCustomer => _customer;

  /// Only a completed local read can establish that there is no native login.
  /// A missing customer snapshot alone also occurs with legacy refresh records.
  bool get isKnownGuest => _loaded && _refresh == null;

  /// Local-only startup work; never refreshes or sends an HTTP request.
  Future<void> initialize() => _load().timeout(const Duration(seconds: 3),
      onTimeout: () => throw const ApiException(ApiFailureKind.timeout));

  Future<T> _storage<T>(Future<T> Function() action) {
    final result = _storageTail.then((_) => action());
    _storageTail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> _load() async {
    if (_loaded) return;
    if (_loading != null) return _loading;
    final generation = _generation;
    final future = () async {
      final value = await _storage(store.read);
      if (generation != _generation) return;
      if (value != null) {
        try {
          final json = jsonDecode(value) as Map<String, dynamic>;
          if (json['schemaVersion'] != null && json['schemaVersion'] != 2) {
            throw const FormatException();
          }
          final token = json['refreshToken'] as String;
          final expires = DateTime.fromMillisecondsSinceEpoch(
              json['expiresAt'] as int,
              isUtc: true);
          if (!_validRefresh(token) || !expires.isAfter(DateTime.now())) {
            throw const FormatException();
          }
          // Refresh-only records from earlier builds remain supported.
          final access = json['accessToken'];
          final accessExpires = json['accessExpiresAt'];
          DateTime? restoredAccessExpires;
          if (access is String &&
              _validAccess(access) &&
              accessExpires is int) {
            restoredAccessExpires =
                DateTime.fromMillisecondsSinceEpoch(accessExpires, isUtc: true);
          }
          _refresh = token;
          _refreshExpires = expires;
          _durableRecord = value;
          _access = restoredAccessExpires == null ? null : access as String;
          _accessExpires = restoredAccessExpires;
          _customer = Customer.tryParse(json['customer']);
        } catch (_) {
          await _storage(() async {
            if (generation == _generation) await store.delete();
          });
        }
      }
      if (generation == _generation) _loaded = true;
    }();
    _loading = future;
    try {
      await future;
    } finally {
      if (identical(_loading, future)) _loading = null;
    }
  }

  static bool _validRefresh(String value) =>
      RegExp(r'^prt_[A-Za-z0-9_-]{43}$').hasMatch(value);

  static bool _validAccess(String value) =>
      RegExp(r'^pat_[A-Za-z0-9_-]{43}$').hasMatch(value);

  Future<int> beginAuthentication() async {
    final clearing = clear();
    final generation = _generation;
    await clearing;
    return generation;
  }

  Future<void> install(Map<String, dynamic> json, int generation) async {
    final access = json['accessToken'];
    final refresh = json['refreshToken'];
    final seconds = json['expiresIn'];
    final refreshSeconds = json['refreshExpiresIn'];
    if (json['tokenType'] != 'Bearer' ||
        access is! String ||
        !_validAccess(access) ||
        refresh is! String ||
        !_validRefresh(refresh) ||
        seconds is! int ||
        seconds <= 0 ||
        refreshSeconds is! int ||
        refreshSeconds <= 0) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    final now = DateTime.now().toUtc();
    final refreshExpires = now.add(Duration(seconds: refreshSeconds));
    final accessExpires = now.add(Duration(seconds: seconds));
    final customer = Customer.tryParse(json['customer']) ?? _customer;
    final record = jsonEncode({
      'schemaVersion': 2,
      'refreshToken': refresh,
      'expiresAt': refreshExpires.millisecondsSinceEpoch,
      'accessToken': access,
      'accessExpiresAt': accessExpires.millisecondsSinceEpoch,
      if (customer != null) 'customer': customer.toSessionJson(),
    });
    await _storage(() async {
      if (generation != _generation) {
        throw const ApiException(ApiFailureKind.cancelled);
      }
      await store.write(record);
    });
    if (generation != _generation) {
      throw const ApiException(ApiFailureKind.cancelled);
    }
    _loaded = true;
    _refresh = refresh;
    _refreshExpires = refreshExpires;
    _access = access;
    _accessExpires = accessExpires;
    _customer = customer;
    _durableRecord = record;
  }

  Future<void> cacheCustomer(Customer customer) async {
    final generation = _generation;
    final rotating = _refreshing;
    if (rotating != null) await rotating;
    await _storage(() async {
      if (generation != _generation || _durableRecord == null) return;
      final record = jsonEncode({
        ...jsonDecode(_durableRecord!) as Map<String, dynamic>,
        'customer': customer.toSessionJson(),
      });
      await store.write(record);
      if (generation == _generation) {
        _durableRecord = record;
        _customer = customer;
      }
    });
  }

  Future<String?> accessToken({String? rejectedToken}) async {
    await initialize();
    if (_access != null &&
        _access != rejectedToken &&
        _accessExpires!
            .isAfter(DateTime.now().add(const Duration(seconds: 30)))) {
      return _access;
    }
    if (_refreshing != null) return _refreshing;
    if (_refresh == null) return null;
    if (!_refreshExpires!.isAfter(DateTime.now())) {
      await clear();
      return null;
    }
    final generation = _generation;
    final credential = _refresh!;
    final previousRecord = _durableRecord!;
    final future = () async {
      var requestStarted = false;
      try {
        // A refresh is single use. Remove its durable copy BEFORE sending so
        // a process death or lost response cannot replay it on next startup.
        await _storage(() async {
          if (generation != _generation) {
            throw const ApiException(ApiFailureKind.cancelled);
          }
          await store.delete();
        });
        if (generation != _generation) {
          throw const ApiException(ApiFailureKind.cancelled);
        }
        requestStarted = true;
        final json = await request(
            ApiEndpoints.authRefresh, {'refreshToken': credential});
        await install(json, generation);
        return _access;
      } catch (error) {
        if (generation == _generation) {
          if (!requestStarted ||
              error is ApiException && error.requestNotSent) {
            // DNS/connect failures have not consumed this single-use token.
            // Keep both the durable record and visible account for a retry.
            await _storage(() async {
              if (generation == _generation) await store.write(previousRecord);
            });
          } else {
            // Never replay a credential after an ambiguous send/response loss.
            await clear();
          }
        }
        rethrow;
      }
    }();
    _refreshing = future;
    try {
      return await future;
    } finally {
      if (identical(_refreshing, future)) _refreshing = null;
    }
  }

  Future<void> revoke() async {
    final generation = _generation;
    await initialize();
    if (generation != _generation) return;
    final credential = _refresh;
    await clear();
    if (credential != null) {
      await request(ApiEndpoints.authRevoke, {'refreshToken': credential});
    }
  }

  Future<void> clear() async {
    _generation++;
    _loaded = true;
    _access = null;
    _accessExpires = null;
    _refresh = null;
    _refreshExpires = null;
    _customer = null;
    _durableRecord = null;
    _refreshing = null;
    onInvalidated?.call();
    await _storage(store.delete);
  }
}
