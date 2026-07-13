/// Base type for every error thrown by `package:smalljson`.
class SmallJsonException implements Exception {
  const SmallJsonException(this.message);

  final String message;

  @override
  String toString() => 'SmallJsonException: $message';
}

/// The payload is not a valid SmallJson envelope.
class SmallJsonFormatException extends SmallJsonException {
  const SmallJsonFormatException(super.message);

  @override
  String toString() => 'SmallJsonFormatException: $message';
}

/// The value cannot be represented in the SmallJson wire format.
class SmallJsonEncodeException extends SmallJsonException {
  const SmallJsonEncodeException(super.message);

  @override
  String toString() => 'SmallJsonEncodeException: $message';
}

/// The current platform cannot handle the requested mode (mode "z" requires
/// `dart:io`, which is unavailable in web builds).
class SmallJsonUnsupportedException extends SmallJsonException {
  const SmallJsonUnsupportedException(super.message);

  @override
  String toString() => 'SmallJsonUnsupportedException: $message';
}
