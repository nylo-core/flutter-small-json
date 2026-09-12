@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:smalljson/smalljson.dart';
import 'package:test/test.dart';

import 'helpers.dart';

const malformedPayloads = <String, String>{
  'not json': 'nope{',
  'not an envelope': '[1,2,3]',
  'wrong version': '{"_sj":2,"m":"p","k":[],"b":null}',
  'missing version': '{"m":"p","k":[],"b":null}',
  'unknown mode': '{"_sj":1,"m":"x","k":[],"b":null}',
  'missing mode': '{"_sj":1,"k":[],"b":null}',
  'missing body': '{"_sj":1,"m":"p","k":[]}',
  'key table with non-strings': '{"_sj":1,"m":"p","k":[1],"b":null}',
  'key table not an array': '{"_sj":1,"m":"p","k":"x","b":null}',
  'unknown container tag': '{"_sj":1,"m":"p","k":[],"b":[9]}',
  'float container tag': '{"_sj":1,"m":"p","k":[],"b":[0.5]}',
  'empty container': '{"_sj":1,"m":"p","k":[],"b":[]}',
  'incomplete object pairs': '{"_sj":1,"m":"p","k":["a"],"b":[0,0]}',
  'key ref out of range': '{"_sj":1,"m":"p","k":["a"],"b":[0,1,true]}',
  'key ref not an int': '{"_sj":1,"m":"p","k":["a"],"b":[0,"a",true]}',
  'raw object inside body': '{"_sj":1,"m":"p","k":[],"b":{"a":1}}',
  'table without refs': '{"_sj":1,"m":"p","k":[],"b":[2]}',
  'table refs not an array': '{"_sj":1,"m":"p","k":["a"],"b":[2,0,[1]]}',
  'row width mismatch': '{"_sj":1,"m":"p","k":["a","b"],"b":[2,[0,1],[1]]}',
  'row not an array': '{"_sj":1,"m":"p","k":["a"],"b":[2,[0],5]}',
  'deflate with bad base64': '{"_sj":1,"m":"z","d":"!!!"}',
  'deflate with bad stream': '{"_sj":1,"m":"z","d":"aGVsbG8="}',
  'deflate without payload': '{"_sj":1,"m":"z"}',
  'deflate with non-string payload': '{"_sj":1,"m":"z","d":5}',
};

void main() {
  const codec = SmallJsonCodec();

  test('packed envelopes have the documented shape', () {
    expect(codec.encode({'a': 1}, modes: 'p'),
        '{"_sj":1,"m":"p","k":["a"],"b":[0,0,1]}');
  });

  test('deflate engages on large payloads and wins', () {
    const eager = SmallJsonCodec(deflateMinBytes: 0);
    final List<Map<String, Object?>> data = users();

    final String packedOnly = eager.encode(data, modes: 'p');
    final String deflated = eager.encode(data, modes: 'pz');

    expect(deflated, contains('"m":"z"'));
    expect(deflated.length, lessThan(packedOnly.length));
    expect(
        deepEquals(codec.decode(deflated), codec.decode(packedOnly)), isTrue);
  });

  test('deflate is skipped below the size threshold', () {
    const lazy = SmallJsonCodec(deflateMinBytes: 1 << 30);

    expect(lazy.encode(users(), modes: 'pz'), contains('"m":"p"'));
  });

  test('tiny payloads never pick deflate', () {
    const eager = SmallJsonCodec(deflateMinBytes: 0);

    expect(eager.encode({'a': 1}, modes: 'pz'), contains('"m":"p"'));
  });

  test('encode requires the packed mode', () {
    expect(() => codec.encode({'a': 1}, modes: 'z'),
        throwsA(isA<SmallJsonEncodeException>()));
  });

  test('decode accepts maps, strings and bytes', () {
    final String envelope = codec.encode({
      'a': 1,
      'b': [1, 2]
    });
    final expected = <String, Object?>{
      'a': 1,
      'b': [1, 2]
    };

    expect(deepEquals(codec.decode(envelope), expected), isTrue);
    expect(deepEquals(codec.decode(jsonDecode(envelope)), expected), isTrue);
    expect(deepEquals(codec.decode(utf8.encode(envelope)), expected), isTrue);
  });

  test('round trips preserve structure exactly', () {
    final data = <String, Object?>{
      'users': users(10),
      'meta': {'total': 10, 'ratio': 0.5, 'next': null},
      'flags': [true, false],
      'unicode': 'Zürich 🚀 日本語',
      'empty': <String, Object?>{},
    };

    final Object? decoded = codec.decode(codec.encode(data));

    expect(deepEquals(decoded, jsonDecode(jsonEncode(data))), isTrue);
  });

  test('supported modes reflect the platform', () {
    // These tests run on the Dart VM, where dart:io zlib is available.
    expect(SmallJsonCodec.supportedModes, 'pz');
  });

  test('envelope sniffing', () {
    expect(SmallJsonCodec.looksLikeEnvelope(jsonDecode('{"_sj":1,"m":"p"}')),
        isTrue);
    expect(
        SmallJsonCodec.looksLikeEnvelope(jsonDecode('{"data":[]}')), isFalse);
    expect(SmallJsonCodec.looksLikeEnvelope('nope'), isFalse);
    expect(SmallJsonCodec.looksLikeEnvelope(null), isFalse);
  });

  test('unsupported payload types are rejected', () {
    expect(() => codec.decode(42), throwsA(isA<SmallJsonFormatException>()));
    expect(() => codec.decode(true), throwsA(isA<SmallJsonFormatException>()));
  });

  test('invalid utf-8 bytes are rejected', () {
    expect(() => codec.decode(<int>[0xff, 0xfe, 0x01]),
        throwsA(isA<SmallJsonFormatException>()));
  });

  test('deflate streams that inflate to invalid utf-8 are rejected', () {
    final List<int> garbage =
        ZLibEncoder(raw: true).convert(<int>[0xff, 0xfe, 0x01]);
    final envelope = '{"_sj":1,"m":"z","d":"${base64.encode(garbage)}"}';

    expect(
        () => codec.decode(envelope), throwsA(isA<SmallJsonFormatException>()));
  });

  group('malformed payloads are rejected', () {
    malformedPayloads.forEach((name, payload) {
      test(name, () {
        expect(() => codec.decode(payload),
            throwsA(isA<SmallJsonFormatException>()));
      });
    });
  });
}
