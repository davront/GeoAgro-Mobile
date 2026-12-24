import 'dart:async';
import 'dart:developer';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../data/repository/app_repository_impl.dart';
import '../routes/app_route_names.dart';
import '../routes/router_config.dart';
import '../storage/app_storage.dart';
import '../widgets/update_required_dialog.dart';
import '../utils/check_before_open.dart';
import '../setting/setup.dart' as app_setup;

/// Сервис для работы с Firebase Cloud Messaging
class FcmService {
  static final FcmService _instance = FcmService._internal();
  factory FcmService() => _instance;
  FcmService._internal();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final AppRepositoryImpl _repository = AppRepositoryImpl();

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onMessageOpenedSub;
  Timer? _tokenRetryTimer;
  int _tokenRetryAttempt = 0;
  static const int _maxTokenRetryAttempts = 10;

  bool _initialized = false;
  int? _pendingPlantationId;
  Future<void> Function()? _onUnreadRefreshRequested;

  String? _fcmToken;
  String? get fcmToken => _fcmToken;

  // initialize() (через _getFcmToken) и syncTokenWithBackend() (после login)
  // могут вызвать _sendTokenToServer() почти одновременно с тем же токеном —
  // приводило к дублирующим POST /api/device-tokens/ и intermittent 500 на
  // бэкенде (подтверждено логами: 201/500 пары с одного IP в одну секунду).
  // Лок гарантирует, что второй одновременный вызов ждёт первый вместо
  // отправки дубликата.
  Future<void>? _inFlightSend;
  String? _lastSentToken;

  // Растёт с каждым входом (syncTokenWithBackend): запоздавший deleteToken
  // прошлого выхода не снимает токен новой сессии.
  int _session = 0;
  Future<void>? _deleting;
  // Между выходом и следующим входом токен на бэкенд не отправляем:
  // onTokenRefresh после deleteToken ушёл бы со старым JWT.
  bool _loggedOut = false;
  // .timeout не отменяет нативный deleteToken: он может завершиться уже
  // после нового входа и погасить взятый к тому моменту токен.
  bool _deleteTimedOut = false;
  Future<void>? _nativeDelete;

  // getToken/deleteToken без сети или Google Play могут висеть бесконечно.
  static const _fcmTimeout = Duration(seconds: 3);

  /// Коллбэк обновления unread badge (подключается из UI).
  void setUnreadRefreshCallback(Future<void> Function()? callback) {
    _onUnreadRefreshRequested = callback;
  }

  /// Инициализация FCM
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      log('FCM Permission status: ${settings.authorizationStatus}');

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        log('User declined notification permission');
        return;
      }

      await _getFcmToken();
      _setupMessageHandlers();

      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _handleNotification(initialMessage, openedFromTap: true);
      }

      _initialized = true;
      log('FCM initialized successfully');
      debugPrint('FCM: initialized');
    } catch (e) {
      log('FCM initialization failed: $e');
      debugPrint('FCM: initialization failed: $e');
      _scheduleTokenRetry();
    }
  }

  /// Явная синхронизация токена с backend (например, сразу после login).
  Future<void> syncTokenWithBackend() async {
    _session++;
    // DELETE прошлого выхода ещё в пути — регистрируемся после него,
    // иначе он снимет только что отправленный токен.
    await _deleting;
    _loggedOut = false;
    if (_deleteTimedOut) {
      _deleteTimedOut = false;
      _fcmToken = null;
      // Ждём сам нативный deleteToken: иначе getToken вернёт ещё живой
      // старый токен, а запоздавший delete погасит его уже на бэкенде.
      await _nativeDelete
          ?.timeout(const Duration(seconds: 10), onTimeout: () {})
          .then((_) {}, onError: (_) {});
    }
    try {
      if (_fcmToken == null || _fcmToken!.isEmpty) {
        await _getFcmToken();
      }
      await _saveTokenToStorage();
      await _sendTokenToServer();
    } catch (e) {
      log('FCM syncTokenWithBackend failed: $e');
      debugPrint('FCM: syncTokenWithBackend failed: $e');
      _scheduleTokenRetry();
    }
  }

  /// Получить FCM token
  Future<void> _getFcmToken() async {
    try {
      _fcmToken = await _messaging.getToken().timeout(_fcmTimeout);
      if (_fcmToken == null || _fcmToken!.isEmpty) {
        debugPrint('FCM: getToken returned null/empty');
        _scheduleTokenRetry();
        return;
      }

      debugPrint('FCM: token acquired');
      _tokenRetryAttempt = 0;
      _tokenRetryTimer?.cancel();
      await _saveTokenToStorage();
      await _sendTokenToServer();

      _tokenRefreshSub?.cancel();
      _tokenRefreshSub = _messaging.onTokenRefresh.listen((newToken) async {
        debugPrint('FCM: token refreshed');
        _fcmToken = newToken;
        await _saveTokenToStorage();
        await _sendTokenToServer();
      });
    } catch (e) {
      log('Error getting FCM token: $e');
      debugPrint('FCM: error getting token: $e');
      _scheduleTokenRetry();
    }
  }

  /// Сохранить token в локальное хранилище
  Future<void> _saveTokenToStorage() async {
    if (_fcmToken == null || _fcmToken!.isEmpty) return;
    await AppStorage.$write(key: StorageKey.fcmToken, value: _fcmToken!);
  }

  /// Отправить token на сервер
  Future<void> _sendTokenToServer() {
    if (_inFlightSend != null) return _inFlightSend!;
    final future = _doSendTokenToServer();
    _inFlightSend = future;
    return future.whenComplete(() => _inFlightSend = null);
  }

  Future<void> _doSendTokenToServer() async {
    if (_fcmToken == null || _fcmToken!.isEmpty || _loggedOut) return;
    if (_fcmToken == _lastSentToken) {
      debugPrint('FCM: token already sent, skip duplicate');
      return;
    }

    final jwt = app_setup.accessToken ??
        await AppStorage.$read(key: StorageKey.accessToken);
    if (jwt == null || jwt.isEmpty) {
      log('Skip device-token sync: user is not authenticated yet');
      debugPrint('FCM: skip backend sync (no jwt yet)');
      return;
    }

    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final platform = defaultTargetPlatform == TargetPlatform.android
          ? 'android'
          : (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android');

      final (deviceModel, osVersion) = await _deviceInfo();

      final response = await _repository.registerDeviceToken(
        token: _fcmToken!,
        platform: platform,
        appVersion: packageInfo.version,
        deviceModel: deviceModel,
        osVersion: osVersion,
      );
      if (response == null) {
        debugPrint('FCM: backend token registration failed (null response)');
        _scheduleTokenRetry();
        return;
      }
      _lastSentToken = _fcmToken;
      log('FCM token sent to backend');
      debugPrint('FCM: token sent to backend');
    } catch (e) {
      log('Error sending FCM token to server: $e');
      debugPrint('FCM: error sending token to backend: $e');
      _scheduleTokenRetry();
    }
  }

  /// «Samsung SM-A515F», «Android 14» — для списка устройств в профиле.
  /// Сбой не должен мешать регистрации токена.
  Future<(String?, String?)> _deviceInfo() async {
    if (defaultTargetPlatform != TargetPlatform.android) return (null, null);
    try {
      final info = await DeviceInfoPlugin().androidInfo;
      final brand = info.manufacturer.isEmpty
          ? ''
          : info.manufacturer[0].toUpperCase() + info.manufacturer.substring(1);
      final model = info.model.toLowerCase().startsWith(brand.toLowerCase())
          ? info.model
          : '$brand ${info.model}'.trim();
      return (model, 'Android ${info.version.release}');
    } catch (e) {
      debugPrint('FCM: device info unavailable: $e');
      return (null, null);
    }
  }

  void _scheduleTokenRetry() {
    if (_tokenRetryAttempt >= _maxTokenRetryAttempts) {
      debugPrint('FCM: max retry attempts reached');
      return;
    }
    _tokenRetryAttempt++;
    _tokenRetryTimer?.cancel();

    // 5, 10, 15 ... 50 секунд (ограниченный линейный backoff)
    final seconds = (_tokenRetryAttempt * 5).clamp(5, 50);
    debugPrint(
        'FCM: scheduling token retry #$_tokenRetryAttempt in ${seconds}s');
    _tokenRetryTimer = Timer(Duration(seconds: seconds), () async {
      await _getFcmToken();
      await _sendTokenToServer();
    });
  }

  /// Настроить обработчики сообщений
  void _setupMessageHandlers() {
    _onMessageSub?.cancel();
    _onMessageOpenedSub?.cancel();

    _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
      log('Received foreground message: ${message.messageId}');
      _handleNotification(message, openedFromTap: false);
    });

    _onMessageOpenedSub =
        FirebaseMessaging.onMessageOpenedApp.listen((message) {
      log('Notification opened app: ${message.messageId}');
      _handleNotification(message, openedFromTap: true);
    });
  }

  /// Обработать уведомление
  void _handleNotification(RemoteMessage message,
      {required bool openedFromTap}) {
    log('Handling notification: ${message.messageId}');
    log('Title: ${message.notification?.title}');
    log('Body: ${message.notification?.body}');
    log('Data: ${message.data}');

    // Обновляем badge при входящем push
    _refreshUnreadBadge();

    if (!openedFromTap) return;

    final plantationIdRaw = message.data['plantation_id'];
    final plantationId = int.tryParse(plantationIdRaw?.toString() ?? '');
    if (plantationId == null || plantationId <= 0) return;

    _navigateToPlantation(plantationId);
  }

  Future<void> _refreshUnreadBadge() async {
    try {
      await _onUnreadRefreshRequested?.call();
    } catch (e) {
      log('Failed to refresh unread badge: $e');
    }
  }

  Future<void> _navigateToPlantation(int plantationId) async {
    // Обязательное обновление: экран открылся бы поверх диалога (или
    // закрыл его при go) и дал работать в старой версии.
    if (UpdateRequiredDialog.isOpen) return;
    final navContext = parentNavigatorKey.currentContext;
    if (navContext == null) {
      _pendingPlantationId = plantationId;
      return;
    }

    _pendingPlantationId = null;
    // Как из списка: без доступа экран не открываем — баннер на текущем.
    final ok = await checkBeforeOpen(navContext,
        () => AppRepositoryImpl().getPlantationDetail(id: plantationId));
    if (!ok || !navContext.mounted || UpdateRequiredDialog.isOpen) return;
    navContext.go(
      "${AppRouteNames.home}${AppRouteNames.plantationView}",
      extra: plantationId,
    );
  }

  /// Вызывайте после появления UI, чтобы обработать отложенный deep-link из push.
  void flushPendingNavigation() {
    final pendingId = _pendingPlantationId;
    if (pendingId == null) return;
    _navigateToPlantation(pendingId);
  }

  /// Подписаться на топик
  Future<void> subscribeToTopic(String topic) async {
    try {
      await _messaging.subscribeToTopic(topic);
      log('Subscribed to topic: $topic');
    } catch (e) {
      log('Error subscribing to topic $topic: $e');
    }
  }

  /// Отписаться от топика
  Future<void> unsubscribeFromTopic(String topic) async {
    try {
      await _messaging.unsubscribeFromTopic(topic);
      log('Unsubscribed from topic: $topic');
    } catch (e) {
      log('Error unsubscribing from topic $topic: $e');
    }
  }

  /// Удалить token (при выходе из аккаунта). Не бросает, ждёт не дольше
  /// ~4 с; хвост (нативный deleteToken) может доработать в фоне.
  Future<void> deleteToken() {
    _loggedOut = true;
    _tokenRetryTimer?.cancel();
    final future = _deleting = _deleteToken();
    return future.timeout(const Duration(seconds: 4), onTimeout: () {});
  }

  Future<void> _deleteToken() async {
    final session = _session;
    // Локально чистим сразу и всегда: сеть и Google Play ниже могут
    // зависнуть, а запоздавшая очистка стёрла бы токен новой сессии.
    var localToken = _fcmToken;
    _fcmToken = null;
    _lastSentToken = null;
    try {
      localToken ??= await AppStorage.$read(key: StorageKey.fcmToken);
      await AppStorage.$delete(key: StorageKey.fcmToken);
    } catch (e) {
      log('Error clearing stored FCM token: $e');
    }

    try {
      localToken ??= await _messaging.getToken().timeout(_fcmTimeout);
    } catch (e) {
      log('FCM getToken on logout failed: $e');
    }

    // Пока шла сеть, мог начаться новый вход — его токен не трогаем.
    if (session != _session) return;
    // Бэкенд и Firebase снимаем параллельно, каждый со своим таймаутом.
    final token = localToken;
    await Future.wait([
      if (token != null && token.isNotEmpty)
        _repository
            .removeDeviceToken(token: token)
            .timeout(const Duration(seconds: 4))
            .then((_) {}, onError: (_) {}),
      (_nativeDelete = _messaging.deleteToken()).timeout(_fcmTimeout).then((_) {
        log('FCM token deleted');
      }, onError: (Object e) {
        if (e is TimeoutException) _deleteTimedOut = true;
        log('Error deleting FCM token: $e');
      }),
    ]);
  }
}
