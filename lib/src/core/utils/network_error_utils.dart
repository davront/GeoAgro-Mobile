import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

/// Классифицирует пойманное исключение как сетевую ошибку — то есть
/// такую, после которой имеет смысл положить операцию в офлайн-очередь
/// вместо показа обычного сообщения об ошибке.
///
/// Решаем по типу, не по тексту: раньше `e.toString()` искал слова
/// 'connection'/'network', и ответ сервера с такими словами уводил
/// операцию в очередь вместо показа ошибки.
///
/// Не путать с `UploadQueueService.isNetworkError` — тот строже (без
/// таймаута ответа и обрыва посреди запроса) и решает автоповтор очереди.
bool isNetworkError(Object? e) {
  // HttpException — «Connection closed before full header was received»
  // и т.п.: соединение оборвалось, ответа сервера нет.
  if (e is SocketException ||
      e is TimeoutException ||
      e is HandshakeException ||
      e is HttpException) {
    return true;
  }
  if (e is! DioException) return false;
  return switch (e.type) {
    DioExceptionType.connectionError ||
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout =>
      true,
    // Обрыв посреди запроса, TLS-handshake и HttpException Dio отдаёт как
    // unknown с исходным исключением внутри.
    DioExceptionType.unknown => isNetworkError(e.error),
    _ => false,
  };
}
