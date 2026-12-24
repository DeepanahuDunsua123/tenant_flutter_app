import 'package:flutter_test/flutter_test.dart';
import 'package:tenant_flutter_application/utils/api_json.dart';

void main() {
  test(
    'pickString skips empty aliases and returns the first populated value',
    () {
      expect(
        pickString(
          {'property_address': '', 'building_address': '12 Main Street'},
          ['property_address', 'building_address'],
        ),
        '12 Main Street',
      );
    },
  );

  test('pickString skips placeholders before trying later aliases', () {
    expect(
      pickString(
        {'building_name': '0', 'building': 'Maple House'},
        ['building_name', 'building'],
      ),
      'Maple House',
    );
  });
}
