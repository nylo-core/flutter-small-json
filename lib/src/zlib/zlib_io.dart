import 'dart:io';

/// Whether raw DEFLATE is available on this platform.
const bool deflateSupported = true;

List<int> inflateRaw(List<int> bytes) => ZLibDecoder(raw: true).convert(bytes);

List<int> deflateRaw(List<int> bytes, int level) =>
    ZLibEncoder(raw: true, level: level).convert(bytes);
