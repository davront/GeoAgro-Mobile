import "dart:convert";
import "dart:developer";
import 'client_info_interceptor.dart';
import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:package_info_plus/package_info_plus.dart";

import "../api/api_constants.dart";
import "../../storage/app_storage.dart";
import "../../routes/router_config.dart";
import "../../routes/app_route_names.dart";
import "../../services/analytics_service.dart";
import "../../services/fcm_service.dart";
import "../../setting/interited_remote_notifair.dart";
import "../../setting/setup.dart";
import "../../widgets/update_required_dialog.dart";
import "../../../feature/home/view/widgets/home_drower.dart"
    show clearUserImageCache, invalidateUserProviders;

class TokenInterceptor extends Interceptor {
  TokenInterceptor._();

  static final TokenInterceptor instance = TokenInterceptor._();

  static const String _retriedKey = 'token_refreshed';

  bool _clearingSession = false;

  /// Dio без перехватчиков для /api/refresh/ и повтора запроса —
  /// иначе их ошибки снова попадут в этот onError. Его адаптер (пул
  /// соединений) общий с ApiService.
  /// Перехватчик здесь один — заголовки клиента, он ошибок не трогает.
  final Dio refreshDio = Dio(BaseOptions(
    baseUrl: ApiConst.baseUrl,
    connectTimeout: ApiConst.connectionTimeout,
    receiveTimeout: ApiConst.receiveTimeout,
  ))
    ..interceptors.add(ClientInfoInterceptor());

  /// Один refresh на все запросы, получившие 401 одновременно.
  Future<String?>? _refreshing;

  /// Новый access или null, если refresh нет или бэк его отверг (истёк,
  /// сменён пароль). Ошибки сети и 5xx пробрасываются как DioException.
  Future<String?> _refreshAccessToken() async {
    final refresh = await AppStorage.$read(key: StorageKey.refreshToken);
    if (refresh == null || refresh.isEmpty) return null;
    final Response<dynamic> response;
    try {
      response = await refreshDio
          .post<dynamic>(ApiConst.apiRefresh, data: {"refresh": refresh});
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 400 || code == 401) return null;
      rethrow;
    }
    final data = response.data;
    final access = data is Map ? data['access'] : null;
    if (access is! String || access.isEmpty) return null;
    await AppStorage.$write(key: StorageKey.accessToken, value: access);
    // Сейчас бэк возвращает тот же refresh; если включат ротацию —
    // сохраняем новый, иначе следующий refresh уйдёт со старым.
    final newRefresh = data['refresh'];
    if (newRefresh is String && newRefresh.isNotEmpty) {
      await AppStorage.$write(key: StorageKey.refreshToken, value: newRefresh);
    }
    accessToken = access;
    log("Access token refreshed");
    return access;
  }

  /// Токен, который «истёк» и после refresh — часы телефона врут.
  /// Для него заранее больше не обновляем, иначе refresh на каждый запрос.
  String? _skewedToken;

  /// exp из JWT наступит в ближайшие 30 с. Подпись не проверяем — это
  /// делает бэк; не разобрали — false, дальше обычный путь через 401.
  @visibleForTesting
  static bool expiresSoon(String jwt, {DateTime? now}) {
    try {
      final parts = jwt.split('.');
      if (parts.length != 3) return false;
      final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final exp = payload is Map ? payload['exp'] : null;
      if (exp is! int) return false;
      final nowSec = (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
      return nowSec >= exp - 30;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    // Access живёт 24 ч: первый запрос дня раньше шёл 401 → refresh →
    // повтор. Обновляем заранее — на один круг до сервера меньше.
    final token = accessToken;
    final path = options.path;
    if (token != null &&
        token != _skewedToken &&
        !path.contains('/api/login/') &&
        !path.contains('/api/refresh/') &&
        expiresSoon(token)) {
      try {
        final access = await (_refreshing ??=
            _refreshAccessToken().whenComplete(() => _refreshing = null));
        if (access != null) {
          options.headers['Authorization'] = 'Bearer $access';
          if (expiresSoon(access)) _skewedToken = access;
        }
      } catch (_) {
        // Нет сети — запрос уходит как есть, дальше обычный путь 401.
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onResponse(
      Response<dynamic> response, ResponseInterceptorHandler handler) async {
    // validateStatus пропускает сюда 4xx (кроме 401): «пароль изменён»
    // приходит так. В 2xx фразу не ищем — текст фермера/задачи с «login
    // again» не должен разлогинивать и стирать черновики.
    final responseData = response.data;
    if (responseData != null && (response.statusCode ?? 0) >= 400) {
      String? errorMessage;

      if (responseData is Map<String, dynamic>) {
        errorMessage = responseData['detail']?.toString() ??
            responseData['message']?.toString() ??
            responseData['error']?.toString();
      } else if (responseData is String) {
        errorMessage = responseData;
      }

      // Check if message indicates auth error (e.g., "Пароль был изменён")
      if (errorMessage != null) {
        final lower = errorMessage.toLowerCase();
        // Сигнал обязательного обновления (400 «Мобил иловани янгилаш
        // керак») из-за validateStatus приходит сюда, а не в onError.
        if (response.statusCode == 400 &&
            (lower.contains('янгилаш керак') ||
                lower.contains('мобил иловани янгилаш') ||
                lower.contains('update required') ||
                lower.contains('version mismatch'))) {
          log("Version mismatch detected (400): $errorMessage");
          final ctx = parentNavigatorKey.currentContext;
          if (ctx != null) {
            _showUpdateDialog(ctx);
          } else {
            log("Warning: parentNavigatorKey.currentContext is null, cannot show update dialog");
          }
          // Завершаем запрос ошибкой, иначе его Future виснет навсегда.
          handler.reject(
            DioException(
              requestOptions: response.requestOptions,
              response: response,
              type: DioExceptionType.badResponse,
              error: 'Update required',
            ),
          );
          return;
        }
        if (lower.contains('пароль был изменён') ||
            lower.contains('password was changed') ||
            lower.contains('войдите заново') ||
            lower.contains('войти заново') ||
            lower.contains('login again') ||
            lower.contains('please login')) {
          log("Auth error message detected in response. Redirecting to login...");
          await _clearSessionAndRedirectToLogin(
              "Redirected to login page from response");
          // Обязательно завершаем handler — иначе Future исходного запроса
          // никогда не резолвится/реджектится, и любой await на нём (в т.ч.
          // getUserInfo() внутри setup() на cold start) виснет навсегда,
          // App.run() не вызывается — чёрный экран без единой ошибки в
          // логах, пока юзер не убьёт процесс вручную.
          handler.reject(
            DioException(
              requestOptions: response.requestOptions,
              response: response,
              type: DioExceptionType.badResponse,
              error: 'Session expired',
            ),
          );
          return;
        }
      }
    }

    super.onResponse(response, handler);
  }

  @override
  Future<void> onError(
      DioException err, ErrorInterceptorHandler handler) async {
    log("TokenInterceptor onError called with status: ${err.response?.statusCode}");

    // Skip interception for login + device-token endpoints; their
    // failures should never log the user out.
    final path = err.requestOptions.path;
    if (path.contains('/api/login/') ||
        path.contains('/api/refresh/') ||
        path.contains('/api/device-tokens')) {
      super.onError(err, handler);
      return;
    }

    // Access живёт 24 ч, refresh — 7 дней. На 401 сначала пробуем получить
    // новый access и повторить запрос; разлогиниваем, только если бэк
    // отверг refresh или повтор снова получил 401 (флаг _retriedKey).
    if (err.response?.statusCode == 401 &&
        err.requestOptions.extra[_retriedKey] != true) {
      final String? access;
      try {
        access = await (_refreshing ??=
            _refreshAccessToken().whenComplete(() => _refreshing = null));
      } on DioException {
        // Нет сети или бэк упал на /api/refresh/ — сессия может быть
        // жива, не стираем данные (в т.ч. офлайн-очередь).
        handler.next(err);
        return;
      }
      if (access != null) {
        final options = err.requestOptions
          ..headers['Authorization'] = 'Bearer $access'
          ..extra[_retriedKey] = true;
        // FormData одноразовая — повторно отправить можно только копию.
        if (options.data is FormData) {
          options.data = (options.data as FormData).clone();
        }
        try {
          handler.resolve(await refreshDio.fetch(options));
        } on DioException catch (e) {
          await onError(e, handler);
        }
        return;
      }
    }

    final responseData = err.response?.data;
    final statusCode = err.response?.statusCode;

    // Check if it's an authentication error (401 or specific error messages)
    bool isAuthError = false;
    bool shouldRedirectToLogin = false;

    // Helper function to check if message indicates auth error.
    // Only matches phrases that explicitly point at re-login; avoids the
    // word "token" alone because backend success messages mention it
    // (e.g. "Device token ro'yxatga olindi").
    bool isAuthErrorMessage(String message) {
      final lower = message.toLowerCase();
      return lower.contains('пароль был изменён') ||
          lower.contains('password was changed') ||
          lower.contains('войдите заново') ||
          lower.contains('войти заново') ||
          lower.contains('login again') ||
          lower.contains('please login') ||
          lower.contains('please sign in') ||
          lower.contains('token is invalid') ||
          lower.contains('invalid token') ||
          lower.contains('token expired') ||
          lower.contains('token has expired') ||
          lower.contains('token not valid');
    }

    // Check for 401 status code
    if (statusCode == 401) {
      isAuthError = true;
      shouldRedirectToLogin = true;
      log("401 error detected in TokenInterceptor - token expired or invalid");
    }

    // Check response data for auth-related messages (even if status code is not 401)
    if (responseData != null) {
      String? errorMessage;

      if (responseData is Map<String, dynamic>) {
        // Check various fields for error messages
        errorMessage = responseData['detail']?.toString() ??
            responseData['message']?.toString() ??
            responseData['error']?.toString();

        // Also check for token error codes
        if (responseData['code'] == 'token_not_valid' ||
            responseData['code'] == 'token_expired') {
          isAuthError = true;
          shouldRedirectToLogin = true;
        }
      } else if (responseData is String) {
        errorMessage = responseData;
      }

      // Check if error message indicates auth error
      if (errorMessage != null && isAuthErrorMessage(errorMessage)) {
        isAuthError = true;
        shouldRedirectToLogin = true;
        log("Auth error detected from message: $errorMessage");
      }
    }

    // If it's an auth error, redirect to login
    if (shouldRedirectToLogin || isAuthError) {
      log("Authentication error detected. Clearing tokens and redirecting to login...");
      await _clearSessionAndRedirectToLogin("Redirected to login page");
      // Обязательно завершаем handler тем же исключением — без этого
      // Future исходного запроса виснет навсегда (см. тот же паттерн в
      // onResponse выше).
      handler.reject(err);
      return;
    }

    super.onError(err, handler);
  }

  /// Очищает токен/сессию и переводит на логин. Общая точка для обоих
  /// путей auth-ошибки (успешный ответ с "пароль изменён" и error-ответ
  /// с 401/токен-кодами) — раньше этот блок был скопирован в оба места.
  Future<void> _clearSessionAndRedirectToLogin(String successLogMessage) async {
    // Best-effort: Firebase-токен удаляется и локально, иначе устройство
    // продолжит получать push прошлого пользователя. Черновики стирает
    // clearAllData. Флаг: ответ на DELETE device-tokens сам может попасть
    // сюда же и запустить выход повторно.
    if (!_clearingSession) {
      _clearingSession = true;
      try {
        // Future(): синхронная ошибка (Firebase не инициализирован) тоже
        // доходит до whenComplete и сбрасывает флаг. Таймаут сети — внутри
        // deleteToken, чтобы к переходу на логин ничего не висело.
        await Future(() => FcmService().deleteToken())
            .whenComplete(() => _clearingSession = false);
      } catch (_) {}
    }
    await AppStorage.clearAllData();
    await AnalyticsService.clearUser();
    accessToken = null;
    userId = 0;
    districtId = 0;
    username = null;

    final ctx = parentNavigatorKey.currentContext;
    if (ctx != null && ctx.mounted) {
      invalidateUserProviders(ProviderScope.containerOf(ctx, listen: false));
      ctx.go(AppRouteNames.login);
      log(successLogMessage);
    } else {
      clearUserImageCache();
      log("Warning: parentNavigatorKey.currentContext is null, cannot navigate to login");
    }
  }

  /// Показывает диалог обновления приложения
  Future<void> _showUpdateDialog(BuildContext context) async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;

      // Каждый запрос с 400 приходит сюда — второй диалог не открываем.
      if (context.mounted && !UpdateRequiredDialog.isOpen) {
        UpdateRequiredDialog.isOpen = true;
        showDialog(
          context: context,
          barrierDismissible: false, // Нельзя закрыть диалог
          builder: (context) {
            // Версия и ссылка — из Remote Config, как в VersionCheckService.
            final remote = InheritedRemoteNotifier.maybeOf(context);
            final latest = remote?.latestVersion ?? '';
            return UpdateRequiredDialog(
              currentVersion: currentVersion,
              requiredVersion: latest.isNotEmpty ? latest : currentVersion,
              downloadUrl: remote?.apkDownloadUrl ?? '',
              sha256: remote?.apkSha256 ?? '',
            );
          },
        );
      }
    } catch (e) {
      log("Error showing update dialog: $e");
    }
  }
}
