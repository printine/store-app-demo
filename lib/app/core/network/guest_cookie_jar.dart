import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';

import '../storage/secure_session_store.dart';
import '../utils/ids.dart';

/// Persists only the store's guest design credential. All other cookies stay
/// in memory. The native platform store uses its own environment/origin scope.
class GuestCookieJar implements CookieJar {
  GuestCookieJar(
      {required this.origin, required this.store, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  static const cookieName = 'printine_customization_guest';
  final Uri origin;
  final SecureSessionStore store;
  final DateTime Function() _now;
  final CookieJar _memory = CookieJar();
  Future<void> _tail = Future.value();
  bool _loaded = false;
  Cookie? _guest;
  String? _identityId;
  @override
  final bool ignoreExpires = false;

  Future<T> _serial<T>(Future<T> Function() work) {
    final result = _tail.then((_) => work());
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Cookie _cookie(String value, DateTime expires) => Cookie(cookieName, value)
    ..path = '/'
    ..secure = true
    ..httpOnly = true
    ..expires = expires.toUtc();

  Future<void> _load() async {
    if (_loaded) return;
    final raw = await store.read();
    Cookie? restored;
    if (raw != null) {
      try {
        if (raw.length > 4096) throw const FormatException();
        final value = jsonDecode(raw);
        if (value is! Map ||
            value['schemaVersion'] != 1 ||
            value['origin'] != origin.origin ||
            value['value'] is! String ||
            !RegExp(r'^[A-Za-z0-9_-]{40,80}$').hasMatch(value['value']) ||
            value['expiresAt'] is! int ||
            value['identityId'] is! String ||
            !RegExp(r'^[a-f0-9-]{36}$').hasMatch(value['identityId']))
          throw const FormatException();
        final expires = DateTime.fromMillisecondsSinceEpoch(value['expiresAt'],
            isUtc: true);
        if (!expires.isAfter(_now())) throw const FormatException();
        restored = _cookie(value['value'], expires);
        _identityId = value['identityId'];
      } catch (_) {
        await store.delete();
      }
    }
    if (restored != null) await _memory.saveFromResponse(origin, [restored]);
    _guest = restored;
    _loaded = true;
  }

  Future<void> _expire() async {
    if (_guest != null && !_guest!.expires!.isAfter(_now())) {
      await store.delete();
      await _memory.saveFromResponse(origin, [
        Cookie(cookieName, '')
          ..path = '/'
          ..maxAge = 0
      ]);
      _guest = null;
      _identityId = null;
    }
  }

  @override
  Future<List<Cookie>> loadForRequest(Uri uri) => _serial(() async {
        // An unrelated origin neither restores nor receives the guest credential.
        if (uri.origin == origin.origin) {
          await _load();
          await _expire();
        }
        return (await _memory.loadForRequest(uri))
            .where((cookie) =>
                cookie.name != cookieName || uri.origin == origin.origin)
            .toList();
      });

  /// Non-secret correlation ID. It grants no server access on its own.
  Future<String?> identity() => _serial(() async {
        await _load();
        await _expire();
        return _identityId;
      });

  @override
  Future<void> saveFromResponse(Uri uri, List<Cookie> cookies) =>
      _serial(() async {
        if (uri.origin != origin.origin) {
          await _memory.saveFromResponse(uri,
              cookies.where((cookie) => cookie.name != cookieName).toList());
          return;
        }
        await _load();
        final accepted = <Cookie>[];
        for (final cookie in cookies) {
          if (cookie.name != cookieName) {
            accepted.add(cookie);
            continue;
          }
          if ((cookie.path ?? '/') != '/' ||
              cookie.domain != null &&
                  cookie.domain!.replaceFirst(RegExp(r'^\.'), '') !=
                      origin.host) continue;
          final expires = cookie.maxAge != null
              ? _now().add(Duration(seconds: cookie.maxAge!))
              : cookie.expires;
          if (cookie.value.isEmpty ||
              expires != null && !expires.isAfter(_now())) {
            await store.delete();
            _guest = null;
            _identityId = null;
            accepted.add(Cookie(cookieName, '')
              ..path = '/'
              ..maxAge = 0);
          } else if (RegExp(r'^[A-Za-z0-9_-]{40,80}$').hasMatch(cookie.value)) {
            // A server session cookie has no durable lifetime; keep it in memory.
            if (expires == null) {
              await store.delete();
              _guest = null;
              _identityId = null;
              accepted.add(cookie);
            } else {
              final normalized = _cookie(cookie.value, expires);
              final identityId = _guest?.value == cookie.value
                  ? _identityId ?? uuidV4()
                  : uuidV4();
              await store.write(jsonEncode({
                'schemaVersion': 1,
                'origin': origin.origin,
                'value': cookie.value,
                'expiresAt': expires.millisecondsSinceEpoch,
                'identityId': identityId
              }));
              _guest = normalized;
              _identityId = identityId;
              accepted.add(normalized);
            }
          }
        }
        await _memory.saveFromResponse(uri, accepted);
      });

  /// Account logout must not discard a separate guest's unmerged designs.
  Future<void> clearTransient() => _serial(() async {
        await _memory.deleteAll();
        if (_guest != null && _guest!.expires!.isAfter(_now())) {
          await _memory.saveFromResponse(origin, [_guest!]);
        }
      });

  @override
  Future<void> deleteAll() => _serial(() async {
        await store.delete();
        await _memory.deleteAll();
        _guest = null;
        _identityId = null;
        _loaded = true;
      });

  @override
  Future<void> delete(Uri uri, [bool withDomainSharedCookie = false]) =>
      _serial(() async {
        if (uri.host == origin.host && uri.origin != origin.origin) return;
        if (uri.origin == origin.origin) {
          await store.delete();
          _guest = null;
          _identityId = null;
          _loaded = true;
        }
        await _memory.delete(uri, withDomainSharedCookie);
      });
}
