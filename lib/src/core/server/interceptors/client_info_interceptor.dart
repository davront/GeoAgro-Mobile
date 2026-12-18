import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Платформа и версия приложения в каждом запросе к API — по ним бэк
/// считает заходы и версии (docs/backend/2026-12-17-user-activity.md).
/// Без них сервер видит нас как `mobile` без версии.
class ClientInfoInterceptor extends Interceptor {
  static Future<String?>? _version;

  static Future<String?> _appVersion() =>
      _version ??= PackageInfo.fromPlatform()
          .then<String?>((info) => info.version)
          .catchError((Object e) {
        debugPrint('ClientInfoInterceptor: no app version: $e');
        return null;
      });

  @override
  Future<void> onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    options.headers['X-Client-Platform'] = Platform.isIOS ? 'ios' : 'android';
    final version = await _appVersion();
    if (version != null) options.headers['X-App-Version'] = version;
    handler.next(options);
  }
}
