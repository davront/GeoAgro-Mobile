import 'package:agro_employee_public/src/core/utils/network_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stripCountryCode', () {
    expect(NetworkUtils.stripCountryCode('+998998648492'), '998648492');
    expect(NetworkUtils.stripCountryCode('998998648492'), '998648492');
    expect(NetworkUtils.stripCountryCode('998648492'), '998648492');
    expect(NetworkUtils.stripCountryCode('+998 90 123 45 67'), '901234567');
    expect(NetworkUtils.stripCountryCode('+998'), '');
    expect(NetworkUtils.stripCountryCode(''), '');
  });
}
