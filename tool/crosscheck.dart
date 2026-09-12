// Maintainer tool: validates this package against vectors produced by the
// nylo/smalljson Laravel package (or any other SmallJson implementation).
//
//   dart run tool/crosscheck.dart <vectors.json> <report.json>
//
// For every vector it checks that the PHP-encoded envelope decodes to the
// exact original data, re-encodes the data to see whether the bytes match
// PHP's output, and emits Dart-deflated envelopes for the other side to
// verify the reverse direction.
import 'dart:convert';
import 'dart:io';

import 'package:smalljson/smalljson.dart';

import '../test/helpers.dart';

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
        'usage: dart run tool/crosscheck.dart <vectors.json> <report.json>');
    exitCode = 64;
    return;
  }

  final gen =
      jsonDecode(File(args[0]).readAsStringSync()) as Map<String, dynamic>;
  const codec = SmallJsonCodec();
  const eager = SmallJsonCodec(deflateMinBytes: 0);

  var failures = 0;
  final results = <Map<String, Object?>>[];

  for (final Map<String, dynamic> v
      in (gen['vectors'] as List).cast<Map<String, dynamic>>()) {
    final name = v['name'] as String;
    final Object? data = v['data'];
    final packed = v['packed'] as String;

    var decodeOk = false;
    try {
      decodeOk = deepEquals(codec.decode(packed), data);
    } on Object catch (e) {
      stderr.writeln('decode threw for "$name": $e');
    }

    final String encoded = codec.encode(data, modes: 'p');
    final encodeExact = encoded == packed;

    var selfOk = false;
    try {
      selfOk = deepEquals(codec.decode(encoded), data);
    } on Object catch (e) {
      stderr.writeln('self round trip threw for "$name": $e');
    }

    // Bytes input path must agree with the string path.
    final bool bytesOk = deepEquals(codec.decode(utf8.encode(packed)), data);

    if (!decodeOk || !selfOk || !bytesOk) failures++;
    results.add({
      'name': name,
      'decodeOk': decodeOk,
      'encodeExact': encodeExact,
      'selfOk': selfOk,
      'bytesOk': bytesOk,
    });
  }

  final zResults = <Map<String, Object?>>[];
  final dartZ = <Map<String, Object?>>[];

  for (final Map<String, dynamic> v
      in (gen['deflate'] as List).cast<Map<String, dynamic>>()) {
    final name = v['name'] as String;
    final Object? data = v['data'];
    final envelope = v['envelope'] as String;

    var ok = false;
    try {
      ok = deepEquals(codec.decode(envelope), data);
    } on Object catch (e) {
      stderr.writeln('z decode threw for "$name": $e');
    }
    if (!ok) failures++;
    zResults.add({'name': name, 'ok': ok});

    final String dartEnvelope = eager.encode(data, modes: 'pz');
    if (!dartEnvelope.contains('"m":"z"')) {
      stderr.writeln('note: dart deflate fell back to "p" for "$name"');
    }
    dartZ.add({'name': name, 'envelope': dartEnvelope});
  }

  File(args[1]).writeAsStringSync(jsonEncode({
    'failures': failures,
    'results': results,
    'deflate': zResults,
    'dartZ': dartZ,
  }));

  final int exact = results.where((r) => r['encodeExact'] == true).length;
  stdout
    ..writeln(
        'packed vectors: ${results.length}, deflate vectors: ${zResults.length}, failures: $failures')
    ..writeln('byte-exact dart encodes: $exact/${results.length}');
  exitCode = failures == 0 ? 0 : 1;
}
