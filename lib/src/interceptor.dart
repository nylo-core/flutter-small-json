import 'package:dio/dio.dart';

import 'codec.dart';
import 'exceptions.dart';

/// A Dio interceptor that advertises SmallJson support to the server and
/// transparently restores the full JSON on SmallJson responses — including
/// error responses (422 validation errors and friends).
///
/// ```dart
/// final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'))
///   ..interceptors.add(SmallJsonInterceptor());
///
/// final response = await dio.get('/users');
/// print(response.data); // plain JSON, as if the server never encoded it
/// ```
///
/// Servers that don't SmallJson-encode a given response (or don't have the
/// package at all) are unaffected: the interceptor only acts on responses
/// with the `application/vnd.smalljson+json` content type.
class SmallJsonInterceptor extends Interceptor {
  SmallJsonInterceptor({
    this.codec = const SmallJsonCodec(),
    this.advertise = true,
    String? modes,
    this.rewriteContentType = true,
    this.requestHeader = SmallJsonCodec.requestHeader,
  }) : modes = modes ?? SmallJsonCodec.supportedModes;

  /// Decodes envelopes; swap in a configured instance if needed.
  final SmallJsonCodec codec;

  /// Whether to add [requestHeader] to outgoing requests. When false the
  /// interceptor only decodes (useful when the server has negotiation off).
  final bool advertise;

  /// The modes advertised to the server: `pz` by default, `p` on web builds
  /// (mode "z" needs `dart:io`).
  final String modes;

  /// Rewrite the response content type to `application/json` after decoding,
  /// so downstream code sees a completely ordinary JSON response.
  final bool rewriteContentType;

  /// Header used to advertise support. Must match the Laravel package's
  /// `smalljson.request_header` config (default `X-Small-Json`).
  final String requestHeader;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (advertise && !_hasRequestHeader(options)) {
      options.headers[requestHeader] = modes;
    }
    handler.next(options);
  }

  @override
  void onResponse(
      Response<dynamic> response, ResponseInterceptorHandler handler) {
    if (_isSmallJson(response)) {
      try {
        _decodeInto(response);
      } on SmallJsonException catch (error, stackTrace) {
        handler.reject(
          DioException(
            requestOptions: response.requestOptions,
            response: response,
            type: DioExceptionType.badResponse,
            error: error,
            stackTrace: stackTrace,
            message: 'Failed to decode a SmallJson response: ${error.message}',
          ),
          true,
        );
        return;
      }
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final Response<dynamic>? response = err.response;
    if (response != null && _isSmallJson(response)) {
      try {
        _decodeInto(response);
        // ignore: vibe_check/swallowed_exception
      } on SmallJsonException {
        // The request already failed; surface the original error untouched.
      }
    }
    handler.next(err);
  }

  bool _hasRequestHeader(RequestOptions options) {
    final String needle = requestHeader.toLowerCase();
    return options.headers.keys
        .any((String key) => key.toLowerCase() == needle);
  }

  bool _isSmallJson(Response<dynamic> response) {
    final ResponseType responseType = response.requestOptions.responseType;
    if (responseType == ResponseType.bytes ||
        responseType == ResponseType.stream) {
      return false; // The caller asked for raw data — leave it alone.
    }
    if (response.data == null) {
      return false;
    }
    final String? contentType =
        response.headers.value(Headers.contentTypeHeader);
    if (contentType == null) {
      return false;
    }
    final String mime = contentType.split(';').first.trim().toLowerCase();
    return mime == SmallJsonCodec.contentType;
  }

  void _decodeInto(Response<dynamic> response) {
    response.data = codec.decode(response.data);
    if (rewriteContentType) {
      response.headers
          .set(Headers.contentTypeHeader, 'application/json; charset=utf-8');
    }
  }
}
