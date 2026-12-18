import 'package:flutter_test/flutter_test.dart';

import 'package:agro_employee_public/src/core/server/api/api.dart';

void main() {
  test('204 is success', () {
    expect(ApiService.deleteResult(204, null), 'success');
  });

  test('200 with a JSON message is success', () {
    // Dio отдаёт JSON уже разобранным — Map, а не строкой.
    expect(
        ApiService.deleteResult(200, {'message': 'Rasm öçirildi'}), 'success');
  });

  test('other 2xx is success', () {
    expect(ApiService.deleteResult(202, null), 'success');
  });

  test('200 with an error key is an error', () {
    expect(ApiService.deleteResult(200, {'error': 'Ruxsat yöq'}),
        isNot('success'));
  });

  test('404 is not_found', () {
    expect(ApiService.deleteResult(404, {'detail': 'Not found.'}), 'not_found');
  });

  test('403 is an error with the server text', () {
    expect(ApiService.deleteResult(403, {'detail': 'Ruxsat yöq'}),
        contains('Ruxsat yöq'));
  });
}
