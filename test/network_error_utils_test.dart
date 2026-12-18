import 'dart:async';
import 'dart:io';

import 'package:agro_employee_public/src/core/utils/network_error_utils.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final req = RequestOptions(path: '/x');

  test('офлайн решается по типу, а не по тексту ошибки', () {
    for (final e in <Object>[
      const SocketException('reset'),
      TimeoutException('t'),
      const HandshakeException('tls'),
      for (final type in [
        DioExceptionType.connectionError,
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      ])
        DioException(requestOptions: req, type: type),
      // Обрыв посреди запроса.
      DioException(requestOptions: req, error: const SocketException('reset')),
      DioException(
          requestOptions: req,
          error: const HttpException(
              'Connection closed before full header was received')),
      DioException(requestOptions: req, error: const HandshakeException('tls')),
    ]) {
      expect(isNetworkError(e), isTrue, reason: '$e');
    }
    expect(isNetworkError(null), isFalse);
    for (final e in <Object>[
      // Ответ сервера со словами connection/network — не офлайн.
      Exception('Database connection failed, network policy'),
      'connection refused',
      DioException(
        requestOptions: req,
        type: DioExceptionType.badResponse,
        message: 'network connection error',
        response: Response(requestOptions: req, statusCode: 500),
      ),
      DioException(requestOptions: req, error: const FormatException('x')),
      DioException(requestOptions: req, type: DioExceptionType.cancel),
    ]) {
      expect(isNetworkError(e), isFalse, reason: '$e');
    }
  });
}
