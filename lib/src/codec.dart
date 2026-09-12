import 'dart:convert';

import 'exceptions.dart';
import 'packer.dart';
import 'zlib/zlib.dart' as zlib;

/// Encodes and decodes SmallJson v1 envelopes.
///
/// The codec is pure Dart apart from mode "z", which uses `dart:io` zlib and
/// is therefore unavailable in web builds — [supportedModes] reflects that.
class SmallJsonCodec {
  const SmallJsonCodec({this.deflateLevel = 6, this.deflateMinBytes = 1024});

  /// Wire format version.
  static const int version = 1;

  /// Content type marking SmallJson response bodies.
  static const String contentType = 'application/vnd.smalljson+json';

  /// Default request header advertising decode support to the server.
  static const String requestHeader = 'X-Small-Json';

  /// The modes this platform can decode: `pz` with `dart:io`, `p` on the web.
  static String get supportedModes => zlib.deflateSupported ? 'pz' : 'p';

  /// DEFLATE level used by [encode] for mode "z".
  final int deflateLevel;

  /// [encode] only attempts mode "z" for envelopes at least this large.
  final int deflateMinBytes;

  /// Whether already-parsed body data looks like an envelope (cheap sniff;
  /// [decode] still validates strictly).
  static bool looksLikeEnvelope(Object? data) =>
      data is Map && data['_sj'] == version;

  /// Decode an envelope back into plain maps, lists and scalars.
  ///
  /// Accepts whatever a transport hands you: the parsed envelope map, the raw
  /// JSON string, or UTF-8 bytes.
  Object? decode(Object? payload) {
    final Map<String, Object?> envelope = _asEnvelope(payload);
    if (envelope['_sj'] != version) {
      throw const SmallJsonFormatException(
          'Payload is not a SmallJson v$version envelope.');
    }

    final Object? mode = envelope['m'];
    final Map<String, Object?> document;
    if (mode == 'z') {
      document = _inflateDocument(envelope);
    } else if (mode == 'p') {
      document = envelope;
    } else {
      throw const SmallJsonFormatException('Unsupported SmallJson mode.');
    }

    final Object? keys = document['k'];
    if (keys is! List) {
      throw const SmallJsonFormatException(
          'The key table must be an array of strings.');
    }
    if (!document.containsKey('b')) {
      throw const SmallJsonFormatException('The envelope is missing its body.');
    }

    return const SmallJsonPacker().unpack(document['b'], keys);
  }

  /// Encode data (anything `jsonEncode` accepts) into an envelope string,
  /// using the smallest of the given [modes]. Mode "p" is always required.
  ///
  /// The Laravel package does this server side; encoding here is useful for
  /// tests, fixtures, storage, or sending SmallJson request bodies.
  String encode(Object? data, {String? modes}) {
    final String effectiveModes = modes ?? supportedModes;
    if (!effectiveModes.contains('p')) {
      throw SmallJsonEncodeException(
          'SmallJson requires mode "p"; got "$effectiveModes".');
    }

    final normalised = jsonDecode(jsonEncode(data)) as Object?;
    final PackedDocument packed = const SmallJsonPacker().pack(normalised);
    final String envelope = jsonEncode(<String, Object?>{
      '_sj': version,
      'm': 'p',
      'k': packed.keys,
      'b': packed.body,
    });

    if (effectiveModes.contains('z') &&
        zlib.deflateSupported &&
        envelope.length >= deflateMinBytes) {
      final List<int> inner = utf8.encode(
          jsonEncode(<String, Object?>{'k': packed.keys, 'b': packed.body}));
      final String candidate = jsonEncode(<String, Object?>{
        '_sj': version,
        'm': 'z',
        'd': base64.encode(zlib.deflateRaw(inner, deflateLevel)),
      });
      if (candidate.length < envelope.length) {
        return candidate;
      }
    }

    return envelope;
  }

  Map<String, Object?> _inflateDocument(Map<String, Object?> envelope) {
    final Object? data = envelope['d'];
    if (data is! String) {
      throw const SmallJsonFormatException(
          'The deflate envelope is missing its "d" payload.');
    }

    final List<int> binary;
    try {
      binary = base64.decode(data);
    } on FormatException catch (e) {
      throw SmallJsonFormatException(
          'The deflate payload is not valid base64: ${e.message}');
    }

    final List<int> inflated;
    try {
      inflated = zlib.inflateRaw(binary);
    } on SmallJsonException {
      rethrow;
    } catch (e) {
      throw SmallJsonFormatException(
          'The deflate payload could not be inflated: $e');
    }

    return _parse(_utf8Decode(inflated));
  }

  Map<String, Object?> _asEnvelope(Object? payload) {
    if (payload is Map) {
      // Shallow re-key; the body under "b" is not copied.
      return payload.map((Object? key, Object? value) =>
          MapEntry(key is String ? key : key.toString(), value));
    }
    if (payload is String) {
      return _parse(payload);
    }
    if (payload is List<int>) {
      return _parse(_utf8Decode(payload));
    }
    throw const SmallJsonFormatException(
        'Unsupported payload type; expected a Map, String or UTF-8 bytes.');
  }

  Map<String, Object?> _parse(String json) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException catch (e) {
      throw SmallJsonFormatException('Payload is not valid JSON: ${e.message}');
    }
    if (decoded is! Map) {
      throw const SmallJsonFormatException(
          'Payload is not a SmallJson envelope.');
    }
    return decoded.cast<String, Object?>();
  }

  String _utf8Decode(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException catch (e) {
      throw SmallJsonFormatException(
          'Payload is not valid UTF-8: ${e.message}');
    }
  }
}
