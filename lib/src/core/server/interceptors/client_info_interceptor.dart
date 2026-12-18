import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Платформа, версия и номер сборки в каждом запросе к API — по ним бэк
/// считает заходы и версии (docs/backend/2026-12-17-user-activity.md).
/// Без них сервер видит нас как `mobile` без версии. Номер сборки
/// отличает тестовые сборки от релиза с той же версией.
class ClientInfoInterceptor extends Interceptor {
  static Future<PackageInfo?>? _info;

  static Future<PackageInfo?> _packageInfo() =>
      _info ??= PackageInfo.fromPlatform()
          .then<PackageInfo?>((info) => info)
          .catchError((Object e) {
        debugPrint('ClientInfoInterceptor: no app version: $e');
        return null;
      });

  @override
  Future<void> onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    options.headers['X-Client-Platform'] = Platform.isIOS ? 'ios' : 'android';
    final info = await _packageInfo();
    if (info != null) {
      options.headers['X-App-Version'] = info.version;
      if (info.buildNumber.isNotEmpty) {
        options.headers['X-App-Build'] = info.buildNumber;
      }
    }
    handler.next(options);
  }
}
