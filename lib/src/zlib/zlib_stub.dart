import '../exceptions.dart';

/// Whether raw DEFLATE is available on this platform.
const bool deflateSupported = false;

Never _unsupported() => throw const SmallJsonUnsupportedException(
      'SmallJson mode "z" requires dart:io, which is unavailable on this '
      'platform. Advertise modes "p" only (the default here).',
    );

List<int> inflateRaw(List<int> bytes) => _unsupported();

List<int> deflateRaw(List<int> bytes, int level) => _unsupported();
