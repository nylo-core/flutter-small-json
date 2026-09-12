import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:smalljson/smalljson.dart';
import 'package:test/test.dart';

import 'helpers.dart';

class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  RequestOptions? lastOptions;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    lastOptions = options;
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody body(String content, int status, String contentType) =>
    ResponseBody.fromString(content, status, headers: {
      Headers.contentTypeHeader: [contentType],
    });

void main() {
  const codec = SmallJsonCodec(deflateMinBytes: 0);

  (Dio, FakeAdapter) makeDio(ResponseBody Function(RequestOptions) handler,
      {SmallJsonInterceptor? interceptor}) {
    final adapter = FakeAdapter(handler);
    final dio = Dio()
      ..httpClientAdapter = adapter
      ..interceptors.add(interceptor ?? SmallJsonInterceptor());
    return (dio, adapter);
  }

  test('advertises support on requests', () async {
    final (Dio dio, FakeAdapter adapter) =
        makeDio((options) => body('{"ok":true}', 200, 'application/json'));

    await dio.get<Object?>('https://api.test/ping');

    expect(adapter.lastOptions!.headers['X-Small-Json'],
        SmallJsonCodec.supportedModes);
  });

  test('does not override an explicit header', () async {
    final (Dio dio, FakeAdapter adapter) =
        makeDio((options) => body('{"ok":true}', 200, 'application/json'));

    await dio.get<Object?>('https://api.test/ping',
        options: Options(headers: {'x-small-json': 'p'}));

    // Dio's header map is case-insensitive; the user's value must survive.
    expect(adapter.lastOptions!.headers['x-small-json'], 'p');
    final List<Object?> values = adapter.lastOptions!.headers.entries
        .where((e) => e.key.toLowerCase() == 'x-small-json')
        .map((e) => e.value)
        .toList();
    expect(values, ['p']);
  });

  test('advertise can be turned off', () async {
    final (Dio dio, FakeAdapter adapter) = makeDio(
        (options) => body('{"ok":true}', 200, 'application/json'),
        interceptor: SmallJsonInterceptor(advertise: false));

    await dio.get<Object?>('https://api.test/ping');

    expect(adapter.lastOptions!.headers.containsKey('X-Small-Json'), isFalse);
  });

  test('decodes packed responses and rewrites the content type', () async {
    final List<Map<String, Object?>> data = users(10);
    final (Dio dio, _) = makeDio((options) =>
        body(codec.encode(data, modes: 'p'), 200, SmallJsonCodec.contentType));

    final Response<Object?> response =
        await dio.get<Object?>('https://api.test/users');

    expect(deepEquals(response.data, jsonDecode(jsonEncode(data))), isTrue);
    expect(response.headers.value(Headers.contentTypeHeader),
        'application/json; charset=utf-8');
  });

  test('decodes deflated responses', () async {
    final List<Map<String, Object?>> data = users(30);
    final (Dio dio, _) = makeDio((options) =>
        body(codec.encode(data, modes: 'pz'), 200, SmallJsonCodec.contentType));

    final Response<Object?> response =
        await dio.get<Object?>('https://api.test/users');

    expect(deepEquals(response.data, jsonDecode(jsonEncode(data))), isTrue);
  });

  test('content type can be preserved', () async {
    final (Dio dio, _) = makeDio(
        (options) =>
            body(codec.encode({'a': 1}), 200, SmallJsonCodec.contentType),
        interceptor: SmallJsonInterceptor(rewriteContentType: false));

    final Response<Object?> response =
        await dio.get<Object?>('https://api.test/thing');

    expect(response.headers.value(Headers.contentTypeHeader),
        SmallJsonCodec.contentType);
  });

  test('plain json responses pass through untouched', () async {
    final (Dio dio, _) =
        makeDio((options) => body('{"plain":true}', 200, 'application/json'));

    final Response<Object?> response =
        await dio.get<Object?>('https://api.test/plain');

    expect(deepEquals(response.data, {'plain': true}), isTrue);
  });

  test('non-json responses pass through untouched', () async {
    final (Dio dio, _) =
        makeDio((options) => body('<h1>hi</h1>', 200, 'text/html'));

    final Response<Object?> response =
        await dio.get<Object?>('https://api.test/page');

    expect(response.data, '<h1>hi</h1>');
  });

  test('error responses are decoded too', () async {
    final errorBody = <String, Object?>{
      'message': 'Invalid.',
      'errors': {
        'name': ['The name field is required.'],
      },
    };
    final (Dio dio, _) = makeDio((options) =>
        body(codec.encode(errorBody), 422, SmallJsonCodec.contentType));

    try {
      await dio.post<Object?>('https://api.test/form');
      fail('expected a DioException');
    } on DioException catch (e) {
      expect(e.response!.statusCode, 422);
      expect(deepEquals(e.response!.data, errorBody), isTrue);
    }
  });

  test('corrupt envelopes surface as DioExceptions', () async {
    final (Dio dio, _) = makeDio((options) => body(
        '{"_sj":1,"m":"p","k":[],"b":[9]}', 200, SmallJsonCodec.contentType));

    try {
      await dio.get<Object?>('https://api.test/broken');
      fail('expected a DioException');
    } on DioException catch (e) {
      expect(e.type, DioExceptionType.badResponse);
      expect(e.error, isA<SmallJsonFormatException>());
    }
  });

  test('byte responses are left alone', () async {
    final String envelope = codec.encode({'a': 1});
    final (Dio dio, _) =
        makeDio((options) => body(envelope, 200, SmallJsonCodec.contentType));

    final Response<List<int>> response = await dio.get<List<int>>(
        'https://api.test/raw',
        options: Options(responseType: ResponseType.bytes));

    expect(utf8.decode(response.data!), envelope);
  });

  test('plain text response type still decodes', () async {
    final data = <String, Object?>{'a': 1, 'b': 'two'};
    final (Dio dio, _) = makeDio(
        (options) => body(codec.encode(data), 200, SmallJsonCodec.contentType));

    final Response<Object?> response = await dio.get<Object?>(
        'https://api.test/thing',
        options: Options(responseType: ResponseType.plain));

    expect(deepEquals(response.data, data), isTrue);
  });
}
