@TestOn('browser')
library;

import 'package:smalljson/smalljson.dart';
import 'package:test/test.dart';

/// Web builds have no dart:io zlib: the codec must advertise packed-only
/// mode, keep decoding mode "p" fine, and fail loudly (not silently) on
/// mode "z" envelopes.
void main() {
  const codec = SmallJsonCodec();

  test('web advertises packed-only mode', () {
    expect(SmallJsonCodec.supportedModes, 'p');
  });

  test('packed envelopes decode on web', () {
    final Object? decoded = codec.decode(
        '{"_sj":1,"m":"p","k":["id","name"],"b":[2,[0,1],[1,"Ada"],[2,"Grace"]]}');

    expect(decoded, [
      {'id': 1, 'name': 'Ada'},
      {'id': 2, 'name': 'Grace'},
    ]);
  });

  test('deflate envelopes throw SmallJsonUnsupportedException on web', () {
    expect(
      () => codec.decode('{"_sj":1,"m":"z","d":"q1YqzUsuyywoUbJSMlSqBQA="}'),
      throwsA(isA<SmallJsonUnsupportedException>()),
    );
  });

  test('encode silently falls back to packed mode on web', () {
    final String envelope = codec.encode({'a': 1}, modes: 'pz');

    expect(envelope, contains('"m":"p"'));
  });
}
