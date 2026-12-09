import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:printine/app/core/config/api_endpoints.dart';
import 'package:printine/app/core/config/app_config.dart';
import 'package:printine/app/core/network/api_client.dart';
import 'package:printine/app/core/network/api_exception.dart';
import 'package:printine/app/core/network/session_transport.dart';

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this.handler);

  Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  final origin = Uri.parse('https://test.printine.dev');

  ApiClient buildClient(_FakeHttpAdapter adapter, SessionTransport session) {
    final dio = Dio()..httpClientAdapter = adapter;
    return ApiClient(
      config: AppConfig(apiOrigin: origin),
      sessionTransport: session,
      dio: dio,
    );
  }

  ResponseBody jsonResponse(
    Object body, {
    int status = 200,
    Map<String, List<String>>? headers,
  }) {
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...?headers,
      },
    );
  }

  test('GET uses the configured origin and carries no mutation marker',
      () async {
    final adapter = _FakeHttpAdapter(
      (options) async => jsonResponse({'ok': true}),
    );
    final client = buildClient(adapter, SessionTransport());

    final result = await client.getJson(ApiEndpoints.catalog);

    expect(result['ok'], isTrue);
    final request = adapter.requests.single;
    expect(
      request.uri.toString(),
      'https://test.printine.dev/api/store/catalog',
    );
    expect(request.headers[Headers.acceptHeader], Headers.jsonContentType);
    expect(request.headers['x-printine-request'], isNull);
  });

  test('mutating request carries x-printine-request: 1', () async {
    final adapter = _FakeHttpAdapter(
      (options) async => jsonResponse({'ok': true}),
    );
    final client = buildClient(adapter, SessionTransport());

    await client.postJson(
      '/api/store/orders',
      data: const {'cart': <Object>[]},
    );

    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.headers['x-printine-request'], '1');
    expect(request.headers[Headers.contentTypeHeader], Headers.jsonContentType);
  });

  test('PATCH and DELETE carry the mutation marker', () async {
    final adapter = _FakeHttpAdapter(
      (options) async => jsonResponse({'ok': true}),
    );
    final client = buildClient(adapter, SessionTransport());

    await client.patchJson('/api/store/account/me', data: const {'phone': '1'});
    await client.deleteJson('/api/store/account/addresses/adr_1');

    expect(adapter.requests, hasLength(2));
    expect(adapter.requests[0].method, 'PATCH');
    expect(adapter.requests[0].headers['x-printine-request'], '1');
    expect(adapter.requests[1].method, 'DELETE');
    expect(adapter.requests[1].headers['x-printine-request'], '1');
  });

  test('session transport stores cookies in memory and reuses them', () async {
    var call = 0;
    final adapter = _FakeHttpAdapter(
      (options) async {
        call++;
        if (call == 1) {
          return jsonResponse(
            {'ok': true},
            headers: {
              'set-cookie': [
                'printine_customer_session=opaque; Path=/; HttpOnly',
              ],
            },
          );
        }
        return jsonResponse({'ok': true});
      },
    );
    final session = SessionTransport();
    final client = buildClient(adapter, session);

    await client.getJson(ApiEndpoints.catalog);
    await client.getJson(ApiEndpoints.catalog);

    expect(adapter.requests, hasLength(2));
    final cookieHeader = adapter.requests[1].headers['cookie'];
    expect(cookieHeader, contains('printine_customer_session=opaque'));
    expect(await session.cookiesFor(origin), hasLength(1));
  });

  test('maps HTTP status failures without retaining a server body', () async {
    final adapter = _FakeHttpAdapter(
      (options) async => jsonResponse(
        {'error': 'private detail that must not be surfaced raw'},
        status: 500,
      ),
    );
    final client = buildClient(adapter, SessionTransport());

    await expectLater(
      client.getJson(ApiEndpoints.catalog),
      throwsA(
        isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiFailureKind.server)
            .having((e) => e.statusCode, 'statusCode', 500)
            .having(
              (e) => e.toString(),
              'toString',
              isNot(contains('private detail')),
            ),
      ),
    );
  });

  test('maps 401 and 404 distinctly', () async {
    final adapter = _FakeHttpAdapter(
      (options) async => jsonResponse({'error': 'x'}, status: 401),
    );
    final client = buildClient(adapter, SessionTransport());
    await expectLater(
      client.getJson(ApiEndpoints.catalog),
      throwsA(
        isA<ApiException>().having(
          (e) => e.kind,
          'kind',
          ApiFailureKind.unauthorized,
        ),
      ),
    );

    adapter.handler =
        (options) async => jsonResponse({'error': 'x'}, status: 404);
    await expectLater(
      client.getJson(ApiEndpoints.catalog),
      throwsA(
        isA<ApiException>().having(
          (e) => e.kind,
          'kind',
          ApiFailureKind.notFound,
        ),
      ),
    );
  });

  test('maps connection errors to the network category', () async {
    final adapter = _FakeHttpAdapter(
      (options) async => throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      ),
    );
    final client = buildClient(adapter, SessionTransport());

    await expectLater(
      client.getJson(ApiEndpoints.catalog),
      throwsA(
        isA<ApiException>().having(
          (e) => e.kind,
          'kind',
          ApiFailureKind.network,
        ),
      ),
    );
  });
}
