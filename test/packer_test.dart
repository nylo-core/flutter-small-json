import 'dart:convert';

import 'package:smalljson/smalljson.dart';
import 'package:test/test.dart';

import 'helpers.dart';

const documents = <String, String>{
  'flat object':
      '{"id":7,"name":"Anthony","admin":true,"score":9.75,"bio":null}',
  'collection':
      '[{"id":1,"name":"Ada"},{"id":2,"name":"Grace"},{"id":3,"name":"Alan"}]',
  'nested collections':
      '{"data":[{"id":1,"tags":["a","b"],"meta":{"views":10}},{"id":2,"tags":[],"meta":{"views":0}}],"links":{"next":null}}',
  'mixed array': '[1,"two",null,true,{"a":1},[2,3],{"a":2}]',
  'empty containers': '{"empty":{},"list":[],"deep":{"also":{}}}',
  'root string': '"hello"',
  'root int': '42',
  'root null': 'null',
  'root bool': 'false',
  'root empty object': '{}',
  'root empty array': '[]',
  'unicode': '{"città":"München","emoji":"🚀🔥","cjk":"日本語のテキスト"}',
  'escapes':
      '{"quote":"say \\"hi\\"","back":"a\\\\b","nl":"line1\\nline2","tab":"\\tx","ctl":"\\u0001\\u001f"}',
  'numeric keys': '{"0":"zero","1":"one","10":"ten","01":"padded"}',
  'same keys different order': '[{"a":1,"b":2},{"b":3,"a":4}]',
  'single object array': '[{"a":1}]',
  'key dedupe across depths': '{"id":1,"child":{"id":2,"child":{"id":3}}}',
  'big numbers':
      '{"big":9223372036854775807,"neg":-9223372036854775807,"float":1.5e300,"small":1.0e-10}',
  'deep nesting': '[[[[[[[[[["deep"]]]]]]]]]]',
  'nulls in rows': '[{"a":null,"b":1},{"a":2,"b":null}]',
  'objects in rows': '[{"u":{"id":1},"n":1},{"u":{"id":2},"n":2}]',
};

void main() {
  const packer = SmallJsonPacker();

  group('round trips', () {
    documents.forEach((name, json) {
      test(name, () {
        final value = jsonDecode(json) as Object?;
        final PackedDocument packed = packer.pack(value);

        // The packed form must itself survive JSON transport unchanged.
        final transported =
            jsonDecode(jsonEncode({'k': packed.keys, 'b': packed.body}))
                as Map<String, Object?>;

        final Object? decoded =
            packer.unpack(transported['b'], transported['k']! as List);

        expect(deepEquals(decoded, value), isTrue,
            reason: 'expected $value, got $decoded');
      });
    });
  });

  test('uniform collections pack to tables', () {
    final PackedDocument packed = packer
        .pack(jsonDecode('[{"id":1,"name":"Ada"},{"id":2,"name":"Grace"}]'));

    expect(packed.keys, ['id', 'name']);
    expect(
        deepEquals(packed.body, [
          2,
          [0, 1],
          [1, 'Ada'],
          [2, 'Grace'],
        ]),
        isTrue);
  });

  test('key order mismatch falls back to a plain list', () {
    final PackedDocument packed =
        packer.pack(jsonDecode('[{"a":1,"b":2},{"b":3,"a":4}]'));

    expect((packed.body! as List).first, SmallJsonPacker.tagList);
  });

  test('single element arrays are not tables', () {
    final PackedDocument packed = packer.pack(jsonDecode('[{"a":1}]'));

    expect((packed.body! as List).first, SmallJsonPacker.tagList);
  });

  test('keys are deduplicated across depths', () {
    final PackedDocument packed =
        packer.pack(jsonDecode('{"id":1,"child":{"id":2,"child":{"id":3}}}'));

    expect(packed.keys, ['id', 'child']);
  });

  test('empty object and empty array stay distinct', () {
    final PackedDocument packed = packer.pack(jsonDecode('{"o":{},"a":[]}'));
    final decoded = packer.unpack(packed.body, packed.keys) as Map;

    expect(decoded['o'], isA<Map<String, Object?>>());
    expect(decoded['a'], isA<List<Object?>>());
  });

  test('object key order is preserved', () {
    final PackedDocument packed =
        packer.pack(jsonDecode('{"z":1,"a":2,"m":3}'));
    final decoded = packer.unpack(packed.body, packed.keys) as Map;

    expect(decoded.keys.toList(), ['z', 'a', 'm']);
  });

  test('packing rejects unsupported types', () {
    expect(() => packer.pack([DateTime.now()]),
        throwsA(isA<SmallJsonEncodeException>()));
  });

  test('unpacking rejects non-string key tables', () {
    expect(() => packer.unpack([0], [1]),
        throwsA(isA<SmallJsonFormatException>()));
  });
}
