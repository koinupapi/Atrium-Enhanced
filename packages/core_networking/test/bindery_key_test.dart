import 'package:core_networking/src/service_health.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Bindery key verification requires an exact nonempty match', () {
    expect(binderyKeyMatches('test-key', {'apiKey': 'test-key'}), isTrue);
    expect(binderyKeyMatches('hello', {'apiKey': 'test-key'}), isFalse);
    expect(binderyKeyMatches('', {'apiKey': ''}), isFalse);
    expect(binderyKeyMatches('test-key', {'mode': 'local_only'}), isFalse);
    expect(binderyKeyMatches('test-key', null), isFalse);
  });
}
