/// Transparently decode SmallJson-encoded API responses with Dio.
///
/// Pairs with the `nylo/smalljson` Laravel package: the server shrinks JSON
/// responses with a compact structural encoding (plus optional deflate), and
/// [SmallJsonInterceptor] restores the original JSON before your app sees it.
library;

export 'src/codec.dart' show SmallJsonCodec;
export 'src/exceptions.dart';
export 'src/interceptor.dart' show SmallJsonInterceptor;
export 'src/packer.dart' show PackedDocument, SmallJsonPacker;
