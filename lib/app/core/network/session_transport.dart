import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import '../storage/secure_session_store.dart';
import 'guest_cookie_jar.dart';
import 'token_session.dart';

/// Native builds use tokens. The optional cookie-only mode supports existing
/// integrations. A configured GuestCookieJar persists only guest design identity.
class SessionTransport {
  SessionTransport({CookieJar? cookieJar, SecureSessionStore? tokenStore})
      : cookieJar = cookieJar ?? CookieJar(),
        tokens = tokenStore == null ? null : TokenSession(tokenStore);

  final TokenSession? tokens;

  final CookieJar cookieJar;
  late final CookieManager cookieManager = CookieManager(cookieJar);

  /// Adds cookie loading/saving to [dio]. Call once per Dio instance.
  void attach(Dio dio) {
    dio.interceptors
        .add(tokens == null ? cookieManager : _GuestCookies(cookieJar));
  }

  Future<List<Cookie>> cookiesFor(Uri uri) => cookieJar.loadForRequest(uri);

  Future<void> clear({bool preserveGuest = false}) async {
    try {
      await tokens?.clear();
    } finally {
      final jar = cookieJar;
      if (preserveGuest && jar is GuestCookieJar) {
        await jar.clearTransient();
      } else {
        await jar.deleteAll();
      }
    }
  }
}

/// Native authentication must never fall back to the registration cookie.
/// Other ephemeral guest cookies keep their existing behavior.
class _GuestCookies extends CookieManager {
  _GuestCookies(super.cookieJar);

  @override
  Future<void> onResponse(
      Response response, ResponseInterceptorHandler handler) {
    _filter(response);
    return super.onResponse(response, handler);
  }

  @override
  Future<void> onError(DioException error, ErrorInterceptorHandler handler) {
    if (error.response != null) _filter(error.response!);
    return super.onError(error, handler);
  }

  void _filter(Response response) {
    final values = response.headers['set-cookie'];
    if (values != null) {
      response.headers.set(
          'set-cookie',
          values
              .where((value) =>
                  !value.trimLeft().startsWith('printine_customer_session='))
              .toList());
    }
  }
}
