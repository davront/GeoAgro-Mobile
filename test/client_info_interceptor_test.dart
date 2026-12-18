import 'dart:typed_data';

import 'package:agro_employee_public/src/core/server/api/api.dart';
import 'package:agro_employee_public/src/core/server/interceptors/client_info_interceptor.dart';
import 'package:agro_employee_public/src/core/server/interceptors/token_interceptor.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Запоминает заголовки запроса и отвечает 200 без сети.
class _CaptureAdapter implements HttpClientAdapter {
  Map<String, dynamic>? headers;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    headers = options.headers;
    return ResponseBody.fromString('{}', 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('каждый запрос несёт платформу и версию приложения', () async {
    PackageInfo.setMockInitialValues(
      appName: 'GeoAgro',
      packageName: 'uz.geoagro.mobile',
      version: '4.3.0',
      buildNumber: '430',
      buildSignature: '',
    );
    final adapter = _CaptureAdapter();
    final dio = Dio()
      ..httpClientAdapter = adapter
      ..interceptors.add(ClientInfoInterceptor());

    await dio.get<dynamic>('https://api.example/api/x/');

    expect(adapter.headers?['X-Client-Platform'], 'android');
    expect(adapter.headers?['X-App-Version'], '4.3.0');
    expect(adapter.headers?['X-App-Build'], '430');
  });

  test('подключён к основному клиенту API и к refresh-клиенту', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'GeoAgro',
      packageName: 'uz.geoagro.mobile',
      version: '4.3.0',
      buildNumber: '430',
      buildSignature: '',
    );
    final adapter = _CaptureAdapter();
    final api = await ApiService.initDio();
    api.httpClientAdapter = adapter;
    await api.get<dynamic>('/api/x/');
    expect(adapter.headers?['X-Client-Platform'], 'android');

    final refresh = TokenInterceptor.instance.refreshDio;
    final refreshAdapter = _CaptureAdapter();
    refresh.httpClientAdapter = refreshAdapter;
    await refresh.get<dynamic>('/api/refresh/');
    expect(refreshAdapter.headers?['X-App-Version'], '4.3.0');
  });
}
