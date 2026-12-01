import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

/// Human-readable message for a DioException so VMs can show the backend's
/// actual error instead of a generic "server error".
class DioErrorUtils {
  const DioErrorUtils._();

  /// Best-effort message for any thrown object, falling back to a generic
  /// Uzbek-localised string. Use this from VM catch-all blocks.
  static String messageFromAny(Object error) {
    if (error is DioException) return message(error);
    if (error is SocketException) {
      return "Internet bilan boğlanib bölmadi.";
    }
    if (error is TimeoutException) {
      return "Sörov vaqti tugadi. Internetni tekşirib qayta urinib köring.";
    }
    if (error is FormatException) {
      return "Maʼlumot formati notöğri.";
    }
    if (error is String && error.trim().isNotEmpty) return error.trim();
    return "Kutilmagan xatolik yuz berdi.";
  }

  static String message(DioException e) {
    // Network-layer problems before any HTTP status came back
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return "Sörov vaqti tugadi. Internetni tekşirib qayta urinib köring.";
      case DioExceptionType.connectionError:
        return "Internet bilan boğlanib bölmadi.";
      case DioExceptionType.cancel:
        return "Sörov bekor qilindi.";
      case DioExceptionType.badCertificate:
        return "Server sertifikati notöğri.";
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        break;
    }

    if (e.error is SocketException) {
      return "Internet bilan boğlanib bölmadi.";
    }

    final code = e.response?.statusCode;
    // Тело 5xx («Internal Server Error», трейс, внутренний detail) —
    // не для экрана.
    if (code != null && code >= 500) return "Serverda xatolik yuz berdi.";

    final fromBody = _fromResponseBody(e.response?.data);
    if (fromBody != null && fromBody.isNotEmpty) return fromBody;

    if (code != null) {
      if (code == 400) return "Yuborilgan maʼlumot notöğri.";
      if (code == 401) return "Avtorizatsiya muddati tugadi.";
      if (code == 403) return "Sizga ruxsat berilmagan.";
      if (code == 404) return "Maʼlumot topilmadi.";
      if (code == 409) return "Uşbu amal ziddiyatga olib keladi.";
      if (code == 413) return "Yuklangan fayl juda katta.";
      return "Kutilmagan xatolik (HTTP $code).";
    }

    // Сырой e.message Dio — английский технический текст, не для экрана.
    return "Kutilmagan xatolik yuz berdi.";
  }

  static String? _fromResponseBody(dynamic data) {
    if (data == null) return null;
    if (data is String) {
      final trimmed = data.trim();
      // HTML-страница ошибки (nginx/Django) — не текст для экрана.
      if (trimmed.isEmpty || trimmed.startsWith('<')) return null;
      return trimmed;
    }
    if (data is Map) {
      // Common DRF / custom error shapes
      for (final key in const ['detail', 'message', 'error']) {
        final v = data[key];
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
      // Field-validation errors: {"field": ["msg"], ...}
      final parts = <String>[];
      data.forEach((field, value) {
        if (value is List && value.isNotEmpty) {
          parts.add("${field.toString()}: ${value.first}");
        } else if (value is String && value.isNotEmpty) {
          parts.add("${field.toString()}: $value");
        }
      });
      if (parts.isNotEmpty) return parts.join('; ');
    }
    if (data is List && data.isNotEmpty) {
      final first = data.first;
      if (first is String) return first;
    }
    return null;
  }
}
