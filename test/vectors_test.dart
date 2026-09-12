@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:smalljson/smalljson.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// Cross-implementation vectors shared with the nylo/smalljson Laravel
/// package. If one of these fails, the wire format broke — bump the version
/// instead of changing the encoding silently.
void main() {
  final fixture =
      jsonDecode(File('test/fixtures/vectors.json').readAsStringSync())
          as Map<String, dynamic>;
  const codec = SmallJsonCodec();

  group('packed vectors', () {
    for (final Map<String, dynamic> vector
        in (fixture['vectors'] as List).cast<Map<String, dynamic>>()) {
      final name = vector['name'] as String;
      final Object? data = vector['data'];
      final packed = vector['packed'] as String;

      test('$name decodes to the original data', () {
        expect(deepEquals(codec.decode(packed), data), isTrue,
            reason: 'expected $data, got ${codec.decode(packed)}');
      });

      test('$name re-encodes losslessly', () {
        final String encoded = codec.encode(data, modes: 'p');
        expect(deepEquals(codec.decode(encoded), data), isTrue);

        // Where PHP and Dart agree on JSON cosmetics (everywhere except
        // float formatting and U+2028 escaping) the bytes match exactly.
        if (vector['dartExactEncode'] == true) {
          expect(encoded, packed);
        }
      });
    }
  });

  group('deflate vectors', () {
    for (final Map<String, dynamic> vector
        in (fixture['deflate'] as List).cast<Map<String, dynamic>>()) {
      final name = vector['name'] as String;
      final Object? data = vector['data'];

      test('$name (PHP-encoded) decodes to the original data', () {
        expect(deepEquals(codec.decode(vector['envelope'] as String), data),
            isTrue);
      });

      test('$name (Dart-encoded) decodes to the original data', () {
        expect(deepEquals(codec.decode(vector['dartEnvelope'] as String), data),
            isTrue);
      });
    }
  });
}
