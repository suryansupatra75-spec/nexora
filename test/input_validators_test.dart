import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/validation/input_validators.dart';

void main() {
  group('InputValidators', () {
    test('validates email format', () {
      expect(InputValidators.email(''), isNotNull);
      expect(InputValidators.email('not-an-email'), isNotNull);
      expect(InputValidators.email('dev@nexora.app'), isNull);
    });

    test('validates minimum password length', () {
      expect(InputValidators.password(''), isNotNull);
      expect(InputValidators.password('1234567'), isNotNull);
      expect(InputValidators.password('12345678'), isNull);
    });

    test('validates display name bounds', () {
      expect(InputValidators.displayName('   '), isNotNull);
      expect(InputValidators.displayName('Alex'), isNull);
      expect(InputValidators.displayName('A' * 81), isNotNull);
    });
  });
}
