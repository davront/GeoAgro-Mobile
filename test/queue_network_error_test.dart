import 'dart:async';
import 'dart:io';

import 'package:agro_employee_public/src/core/queue/upload_queue_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final req = RequestOptions(path: '/x');

  test('недошедший запрос остаётся в очереди, остальное — failed', () {
    for (final e in <Object>[
      DioException(
          requestOptions: req, type: DioExceptionType.connectionError),
      DioException(
          requestOptions: req, type: DioExceptionType.connectionTimeout),
    ]) {
      expect(UploadQueueService.isNetworkError(e), isTrue, reason: '$e');
    }
    for (final e in <Object>[
      // Сервер мог уже создать плантацию — автоповтор дал бы дубль.
      TimeoutException('t'),
      DioException(
          requestOptions: req, type: DioExceptionType.receiveTimeout),
      // Обрыв посреди запроса: тело могло уже дойти до сервера.
      DioException(
          requestOptions: req, error: const SocketException('reset')),
      const SocketException('reset'),
      DioException(
        requestOptions: req,
        type: DioExceptionType.connectionError,
        response: Response(requestOptions: req, statusCode: 502),
      ),
      const FormatException('x'),
    ]) {
      expect(UploadQueueService.isNetworkError(e), isFalse, reason: '$e');
    }
  });
}
