import 'dart:typed_data';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import 'api_exception.dart';
import 'session_transport.dart';

/// Small Dio boundary used by repositories.
///
/// It intentionally has no logging interceptor: request bodies, cookies and
/// account data must not be written to logs. Mutating requests carry the
/// current consumer request marker; no write endpoint is called by this
/// foundation.
class ApiClient {
  ApiClient({
    required AppConfig config,
    SessionTransport? sessionTransport,
    Dio? dio,
  })  : _dio = dio ?? Dio(),
        sessionTransport = sessionTransport ?? SessionTransport(),
        _origin = config.apiOrigin {
    _dio.options = BaseOptions(
      baseUrl: config.apiOrigin.toString(),
      connectTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      responseType: ResponseType.json,
      headers: const {
        Headers.acceptHeader: Headers.jsonContentType,
      },
    );
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final method = options.method.toUpperCase();
          if (method != 'GET' && method != 'HEAD') {
            options.headers['x-printine-request'] = '1';
          }
          handler.next(options);
        },
      ),
    );
    this.sessionTransport.attach(_dio);
    this.sessionTransport.tokens?.request =
        (path, body) => _send('POST', path, data: body, authenticate: false);
  }

  final Dio _dio;
  final Uri _origin;
  final SessionTransport sessionTransport;
  Uri get apiOrigin => _origin;

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
  }) =>
      _send('GET', path,
          queryParameters: queryParameters, cancelToken: cancelToken);

  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
  }) =>
      _send('POST', path,
          data: data,
          queryParameters: queryParameters,
          cancelToken: cancelToken);

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Object? data,
    CancelToken? cancelToken,
  }) =>
      _send('PATCH', path, data: data, cancelToken: cancelToken);

  Future<Map<String, dynamic>> putJson(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
  }) =>
      _send('PUT', path,
          data: data,
          queryParameters: queryParameters,
          cancelToken: cancelToken);

  /// Preview pixels are uploaded as the original binary, never JSON/base64.
  Future<Map<String, dynamic>> postBytes(
    String path, {
    required Uint8List bytes,
    required String contentType,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
  }) =>
      _request(() => _sendResponse('POST', path,
          data: bytes,
          contentType: contentType,
          queryParameters: queryParameters,
          cancelToken: cancelToken));

  /// Rebuild the form for each authenticated attempt: Dio consumes a form
  /// stream on send, so a 401 retry cannot reuse the first FormData instance.
  Future<Map<String, dynamic>> postImage(
    String path, {
    required Uint8List bytes,
    required String filename,
    required String mimeType,
    CancelToken? cancelToken,
  }) =>
      _request(() => _sendResponse('POST', path,
          dataFactory: () => FormData.fromMap({
                'image': MultipartFile.fromBytes(bytes,
                    filename: filename,
                    contentType: DioMediaType.parse(mimeType)),
              }),
          contentType: Headers.multipartFormDataContentType,
          cancelToken: cancelToken));

  /// Bound the expanded and compressed design independently, matching the
  /// store's design-request contract. The same immutable bytes survive a 401.
  Future<Map<String, dynamic>> sendDesign(
    String method,
    String path, {
    required Map<String, dynamic> data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
  }) async {
    if (!const ['POST', 'PUT'].contains(method))
      throw ArgumentError.value(method);
    final expanded = utf8.encode(jsonEncode(data));
    if (expanded.length > 32 * 1024 * 1024 + 64 * 1024) {
      throw const ApiException(ApiFailureKind.payloadTooLarge);
    }
    final bytes = Uint8List.fromList(gzip.encode(expanded));
    if (bytes.length > 8 * 1024 * 1024) {
      throw const ApiException(ApiFailureKind.payloadTooLarge);
    }
    return _request(() => _sendResponse(method, path,
        data: bytes,
        extraHeaders: const {'content-encoding': 'gzip'},
        queryParameters: queryParameters,
        cancelToken: cancelToken));
  }

  /// The POD host registers only store-owned image/model/font URLs. Read a
  /// bounded stream; never buffer an unbounded response or follow redirects.
  Future<({Uint8List bytes, String mimeType})> getPodResource(String path,
      {CancelToken? cancelToken, int maximumBytes = 25 * 1024 * 1024}) async {
    final uri = _origin.resolve(path);
    final previewPath = RegExp(
            r'^/api/store/(?:customizations/cd_|easy-customizations/ec_)[a-f0-9-]{36}/preview$')
        .hasMatch(uri.path);
    if (uri.origin != _origin.origin ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment ||
        !(previewPath &&
                (uri.queryParameters.isEmpty ||
                    uri.queryParameters.length == 1 &&
                        RegExp(r'^[1-9][0-9]*$')
                            .hasMatch(uri.queryParameters['revision'] ?? '')) ||
            const [
              '/api/store/customization-images/',
              '/api/store/customization-model-assets/',
              '/api/store/easy-customization-assets/',
              '/api/store/catalog-images/',
              '/api/store/printine-images/',
              '/api/store/product-media/',
              '/api/v1/editor/'
            ].any(uri.path.startsWith))) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return _safe(() async {
      final response = await _sendResponse('GET', uri.toString(),
          responseType: ResponseType.stream, cancelToken: cancelToken);
      final mime = response.headers
          .value(Headers.contentTypeHeader)
          ?.split(';')
          .first
          .trim()
          .toLowerCase();
      if (mime == null ||
          !const {
            'image/png',
            'image/jpeg',
            'image/webp',
            'image/gif',
            'image/svg+xml',
            'font/woff',
            'font/woff2',
            'font/ttf',
            'font/otf',
            'font/collection',
            'application/font-woff',
            'application/x-font-ttf',
            'application/x-font-opentype',
            'application/vnd.ms-opentype',
            'model/gltf-binary',
            'application/octet-stream',
          }.contains(mime)) {
        (response.data as ResponseBody?)?.stream.listen(null).cancel();
        throw const ApiException(ApiFailureKind.invalidResponse);
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in (response.data as ResponseBody).stream) {
        if (cancelToken?.isCancelled == true) {
          throw const ApiException(ApiFailureKind.cancelled);
        }
        if (builder.length + chunk.length > maximumBytes) {
          throw const ApiException(ApiFailureKind.payloadTooLarge);
        }
        builder.add(chunk);
      }
      if (builder.isEmpty)
        throw const ApiException(ApiFailureKind.invalidResponse);
      return (bytes: builder.takeBytes(), mimeType: mime);
    });
  }

  Future<Map<String, dynamic>> deleteJson(
    String path, {
    Object? data,
    CancelToken? cancelToken,
  }) =>
      _send('DELETE', path, data: data, cancelToken: cancelToken);

  /// Private order images use the same authenticated boundary as JSON. They
  /// must never be loaded with Image.network or forwarded to another origin.
  Future<Uint8List> getOrderPreview(
    String path, {
    String? guestAccessToken,
    CancelToken? cancelToken,
  }) async {
    final parsed = Uri.tryParse(path);
    final uri = parsed == null ? null : _origin.resolveUri(parsed);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.origin != _origin.origin ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !RegExp(r'^/api/store/orders/[^/]+/items/(?:[0-9]|[1-4][0-9])/preview$')
            .hasMatch(uri.path)) {
      throw const ApiException(ApiFailureKind.invalidResponse);
    }
    return _safe(() async {
      final response = await _sendResponse('GET', uri.toString(),
          responseType: ResponseType.bytes,
          queryParameters: {
            if (guestAccessToken != null && guestAccessToken.isNotEmpty)
              'access_token': guestAccessToken,
          },
          cancelToken: cancelToken);
      final type =
          response.headers.value(Headers.contentTypeHeader)?.split(';').first;
      final bytes = response.data;
      if (!const ['image/png', 'image/jpeg', 'image/webp'].contains(type) ||
          bytes is! List<int> ||
          bytes.isEmpty ||
          bytes.length > 20 * 1024 * 1024) {
        throw const ApiException(ApiFailureKind.invalidResponse);
      }
      return Uint8List.fromList(bytes);
    });
  }

  bool _usesIdentity(String path) {
    final uri = _origin.resolve(path);
    return uri.origin == _origin.origin &&
        (uri.path.startsWith('/api/store/') ||
            uri.path.startsWith('/api/v1/editor/')) &&
        !uri.path.startsWith('/api/store/auth/') &&
        !uri.path.startsWith('/api/store/products/') &&
        !const {
          '/api/store/account/login',
          '/api/store/account/register',
          '/api/store/catalog',
          '/api/store/cart-products',
          '/api/store/products',
          '/api/store/shipping/destinations',
          '/api/store/checkout/config',
        }.contains(uri.path);
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    bool authenticate = true,
  }) =>
      _request(() => _sendResponse(method, path,
          data: data,
          queryParameters: queryParameters,
          cancelToken: cancelToken,
          authenticate: authenticate));

  Future<Response<Object?>> _sendResponse(
    String method,
    String path, {
    Object? data,
    Object? Function()? dataFactory,
    String contentType = Headers.jsonContentType,
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    bool authenticate = true,
    ResponseType responseType = ResponseType.json,
  }) async {
    final tokens = sessionTransport.tokens;
    final useIdentity = authenticate && _usesIdentity(path) && tokens != null;
    final generation = tokens?.generation;
    String? access;
    // Keep native-storage errors inside the same user-safe API boundary.
    if (useIdentity) access = await tokens.accessToken();
    Future<Response<Object?>> send() async {
      void checkSession() {
        if (useIdentity && generation != tokens.generation) {
          throw const ApiException(ApiFailureKind.cancelled);
        }
      }

      checkSession();
      final response = await _dio.request<Object?>(
        path,
        data: dataFactory == null ? data : dataFactory(),
        queryParameters: queryParameters,
        cancelToken: cancelToken,
        options: Options(
          method: method,
          responseType: responseType,
          contentType: contentType,
          // Never forward credentials through a redirect to another host.
          followRedirects: tokens == null && responseType == ResponseType.json,
          headers: {
            ...?extraHeaders,
            if (responseType == ResponseType.bytes)
              Headers.acceptHeader: 'image/png,image/jpeg,image/webp',
            if (access != null) 'Authorization': 'Bearer $access',
          },
        ),
      );
      checkSession();
      return response;
    }

    try {
      return await send();
    } on DioException catch (error) {
      if (!useIdentity || access == null || error.response?.statusCode != 401)
        rethrow;
      if (generation != tokens.generation) {
        throw const ApiException(ApiFailureKind.cancelled);
      }
      access = await tokens.accessToken(rejectedToken: access);
      if (access == null) rethrow;
      try {
        return await send();
      } on DioException catch (retryError) {
        if (retryError.response?.statusCode == 401) await tokens.clear();
        rethrow;
      }
    }
  }

  Future<Map<String, dynamic>> _request(
    Future<Response<Object?>> Function() send,
  ) =>
      _safe(() async {
        final response = await send();
        final data = response.data;
        if (data is Map<String, dynamic>) return data;
        if (data is Map) return data.cast<String, dynamic>();
        if (data == null && response.statusCode == 204) return const {};
        throw const ApiException(ApiFailureKind.invalidResponse);
      });

  Future<T> _safe<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on ApiException {
      rethrow;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    } on FormatException {
      throw const ApiException(ApiFailureKind.invalidResponse);
    } catch (_) {
      throw const ApiException(ApiFailureKind.unknown);
    }
  }
}
