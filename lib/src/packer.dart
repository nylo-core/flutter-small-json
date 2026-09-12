import 'exceptions.dart';

/// The two halves of a packed document: the key table and the packed body.
class PackedDocument {
  const PackedDocument(this.keys, this.body);

  final List<String> keys;
  final Object? body;
}

/// The structural transform of the SmallJson wire format.
///
/// Values are expected in `jsonDecode()` form: maps, lists, numbers, strings,
/// booleans and null. Normalise anything else with
/// `jsonDecode(jsonEncode(data))` before packing.
class SmallJsonPacker {
  const SmallJsonPacker();

  static const int tagObject = 0;
  static const int tagList = 1;
  static const int tagTable = 2;

  PackedDocument pack(Object? value) {
    final keys = <String>[];
    final indexByKey = <String, int>{};
    final Object? body = _packNode(value, keys, indexByKey);
    return PackedDocument(keys, body);
  }

  Object? unpack(Object? body, List<Object?> keys) {
    final table = <String>[];
    for (final key in keys) {
      if (key is! String) {
        throw const SmallJsonFormatException(
            'The key table may only contain strings.');
      }
      table.add(key);
    }
    return _unpackNode(body, table);
  }

  Object? _packNode(
      Object? value, List<String> keys, Map<String, int> indexByKey) {
    if (value is Map) {
      final node = <Object?>[tagObject];
      value.forEach((Object? key, Object? item) {
        node
          ..add(_keyRef(key is String ? key : key.toString(), keys, indexByKey))
          ..add(_packNode(item, keys, indexByKey));
      });
      return node;
    }
    if (value is List) {
      final List<String>? tableKeys = _tableKeys(value);
      if (tableKeys != null) {
        final node = <Object?>[
          tagTable,
          [for (final key in tableKeys) _keyRef(key, keys, indexByKey)],
        ];
        for (final Object? row in value) {
          node.add(<Object?>[
            for (final Object? item in (row as Map).values)
              _packNode(item, keys, indexByKey),
          ]);
        }
        return node;
      }
      return <Object?>[
        tagList,
        for (final Object? item in value) _packNode(item, keys, indexByKey),
      ];
    }
    if (value == null || value is num || value is String || value is bool) {
      return value;
    }
    throw SmallJsonEncodeException(
        'Cannot pack a value of type ${value.runtimeType}; normalise input '
        'with jsonDecode(jsonEncode(data)) first.');
  }

  /// The shared key list when every element is a map with identical keys in
  /// identical order (and there are at least two of them), null otherwise.
  List<String>? _tableKeys(List<Object?> list) {
    if (list.length < 2) {
      return null;
    }
    List<String>? keys;
    for (final item in list) {
      if (item is! Map) {
        return null;
      }
      final itemKeys = <String>[
        for (final Object? key in item.keys)
          key is String ? key : key.toString(),
      ];
      if (keys == null) {
        keys = itemKeys;
      } else if (!_sameKeys(keys, itemKeys)) {
        return null;
      }
    }
    return keys;
  }

  bool _sameKeys(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }

  int _keyRef(String key, List<String> keys, Map<String, int> indexByKey) {
    final int? existing = indexByKey[key];
    if (existing != null) {
      return existing;
    }
    final int index = keys.length;
    keys.add(key);
    indexByKey[key] = index;
    return index;
  }

  Object? _unpackNode(Object? node, List<String> keys) {
    if (node is Map) {
      throw const SmallJsonFormatException(
          'Unexpected raw object inside a packed body.');
    }
    if (node is! List) {
      return node;
    }
    final Object? tag = node.isEmpty ? null : node[0];
    if (tag is int) {
      switch (tag) {
        case tagObject:
          return _unpackObject(node, keys);
        case tagList:
          return _unpackList(node, keys);
        case tagTable:
          return _unpackTable(node, keys);
      }
    }
    throw const SmallJsonFormatException(
        'Invalid container tag inside a packed body.');
  }

  Map<String, Object?> _unpackObject(List<Object?> node, List<String> keys) {
    if (node.length.isEven) {
      throw const SmallJsonFormatException(
          'A packed object must hold complete key/value pairs.');
    }
    final object = <String, Object?>{};
    for (var i = 1; i < node.length; i += 2) {
      object[_keyAt(node[i], keys)] = _unpackNode(node[i + 1], keys);
    }
    return object;
  }

  List<Object?> _unpackList(List<Object?> node, List<String> keys) => [
        for (var i = 1; i < node.length; i++) _unpackNode(node[i], keys),
      ];

  List<Map<String, Object?>> _unpackTable(
      List<Object?> node, List<String> keys) {
    final Object? refs = node.length > 1 ? node[1] : null;
    if (refs is! List) {
      throw const SmallJsonFormatException(
          'A packed collection must list its keys first.');
    }
    final names = <String>[for (final Object? ref in refs) _keyAt(ref, keys)];
    final rows = <Map<String, Object?>>[];
    for (var i = 2; i < node.length; i++) {
      final Object? row = node[i];
      if (row is! List || row.length != names.length) {
        throw const SmallJsonFormatException(
            'A packed collection row must match its key list.');
      }
      final object = <String, Object?>{};
      for (var j = 0; j < row.length; j++) {
        object[names[j]] = _unpackNode(row[j], keys);
      }
      rows.add(object);
    }
    return rows;
  }

  String _keyAt(Object? ref, List<String> keys) {
    if (ref is! int || ref < 0 || ref >= keys.length) {
      throw const SmallJsonFormatException(
          'Key reference does not point into the key table.');
    }
    return keys[ref];
  }
}
