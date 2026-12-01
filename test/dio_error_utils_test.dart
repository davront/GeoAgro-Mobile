import 'package:agro_employee_public/src/core/utils/dio_error_utils.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _bad(int code, Object? data) {
  final req = RequestOptions(path: '/x');
  return DioException(
    requestOptions: req,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: req, statusCode: code, data: data),
  );
}

void main() {
  test('тело 5xx не попадает на экран', () {
    expect(DioErrorUtils.message(_bad(500, 'Internal Server Error')),
        'Serverda xatolik yuz berdi.');
    expect(DioErrorUtils.message(_bad(502, {'detail': 'db at 10.0.0.5'})),
        'Serverda xatolik yuz berdi.');
  });

  test('detail 4xx показывается как есть', () {
    expect(DioErrorUtils.message(_bad(400, {'detail': 'Kontur band'})),
        'Kontur band');
  });
}
