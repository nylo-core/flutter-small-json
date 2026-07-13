import 'package:smalljson/smalljson.dart';
import 'package:test/test.dart';

void main() {
  test('exceptions carry their message and name in toString', () {
    const cases = <SmallJsonException, String>{
      SmallJsonException('base'): 'SmallJsonException: base',
      SmallJsonFormatException('bad envelope'):
          'SmallJsonFormatException: bad envelope',
      SmallJsonEncodeException('bad value'):
          'SmallJsonEncodeException: bad value',
      SmallJsonUnsupportedException('no zlib'):
          'SmallJsonUnsupportedException: no zlib',
    };

    cases.forEach((exception, expected) {
      expect(exception.toString(), expected);
      expect(exception.message, expected.split(': ').last);
    });
  });

  test('specialised exceptions are catchable as SmallJsonException', () {
    expect(const SmallJsonFormatException('x'), isA<SmallJsonException>());
    expect(const SmallJsonEncodeException('x'), isA<SmallJsonException>());
    expect(const SmallJsonUnsupportedException('x'), isA<SmallJsonException>());
  });
}
