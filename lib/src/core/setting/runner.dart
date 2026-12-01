import "dart:async";
import "dart:developer";
import "dart:io";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:firebase_core/firebase_core.dart";
import "package:firebase_crashlytics/firebase_crashlytics.dart";
import "package:dio/dio.dart" show DioException, DioExceptionType;
import "package:http/http.dart" show ClientException;

import "setup.dart";
import "app.dart";
import "../setting/remote_controller.dart";

/// Пойманные сетевые/плагинные ошибки, которые не являются багами
/// приложения — соединение оборвалось при стриминге картинки,
/// google_maps_flutter гоняется за уже удалённым маркером и т.п. Их
/// репортим в Crashlytics как non-fatal, чтобы не терять сигнал, но не
/// портить crash-free rate тем, что нельзя починить на нашей стороне.
@visibleForTesting
bool isBenignError(Object error, [StackTrace? stack]) {
  // HttpException при загрузке картинки — соединение оборвалось
  // посреди стрима байтов (плохое покрытие/переключение сети во время
  // просмотра фото). Точный текст сообщения варьируется в зависимости
  // от того, где именно сокет оборвался ("Connection closed while
  // receiving data", "Software caused connection abort" и т.п.) —
  // класс исключения уже однозначно указывает на сетевую причину.
  if (error is HttpException) return true;

  // SocketException при загрузке картинки — тот же сетевой обрыв
  // соединения (например "Software caused connection abort"), просто
  // другой подтип исключения долетает до FlutterError.onError в
  // зависимости от того, на каком этапе HTTP-стрима порвалось.
  if (error is SocketException) return true;

  // ClientException (package:http) — тот же оборванный стрим картинки,
  // но прилетает через http-based image loader (не dart:io напрямую),
  // например "Connection closed while receiving data".
  if (error is ClientException) return true;

  // Dio без ответа сервера: обрыв или таймаут соединения.
  if (error is DioException &&
      error.response == null &&
      (error.type == DioExceptionType.connectionError ||
          error.type == DioExceptionType.connectionTimeout)) {
    return true;
  }

  // Realtime Remote Config не достучался до сервера (onConfigUpdated).
  if (error is PlatformException && error.code == 'firebase_remote_config') {
    return true;
  }

  // Юзер запретил камеру/галерею — не баг.
  if (error is PlatformException && error.code.endsWith('access_denied')) {
    return true;
  }

  // Баг Flutter: null-check в EditableText при скролле с открытым
  // контекстным меню. Со --split-debug-info имён в стеке нет — не сработает.
  if (error is TypeError &&
      stack.toString().contains('_handleContextMenuOnScroll')) {
    return true;
  }

  // google_maps_flutter иногда зовёт hideInfoWindow на markerId,
  // который уже удалён из Set<Marker> (гонка между пересборкой
  // маркеров и открытым InfoWindow) — баг самого плагина, не нашего
  // кода, апстрим-фикса нет.
  if (error is PlatformException &&
      error.code == 'Invalid markerId' &&
      (error.message?.contains('hideInfoWindow') ?? false)) {
    return true;
  }

  // updateMarkers падает в нативном BitmapFactory.decodeByteArray на
  // некоторых Android OEM (замечено на vivo) — PNG-байты из
  // MarkerIconUtils валидны и успешно кодируются на Dart-стороне, но
  // decode ломается уже в самом Google Maps SDK на устройстве. Ошибка
  // прилетает из platform channel (updateMarkers), Dart-side try/catch
  // вокруг генерации иконки её не перехватывает.
  if (error is PlatformException &&
      error.code == 'IllegalArgumentException' &&
      (error.message?.contains('valid image') ?? false)) {
    return true;
  }

  return false;
}

void run() {
  // В release debugPrint пишет в logcat, а в логах репозитория есть тела
  // ответов (ФИО, телефоны, координаты) — глушим.
  if (kReleaseMode) debugPrint = (String? message, {int? wrapWidth}) {};
  runZonedGuarded<void>(
    () async {
      await setup();
      await SystemChrome.setPreferredOrientations(
        [DeviceOrientation.portraitUp],
      );

      // Firebase не поднялся — Crashlytics сам бросит [core/no-app];
      // остаются стандартные обработчики (presentError в консоль).
      if (Firebase.apps.isNotEmpty) {
        FlutterError.onError = (details) {
          log(
            "flutter_error: ${details.exception}",
            error: details.exception,
            stackTrace: details.stack,
          );
          if (isBenignError(details.exception, details.stack)) {
            FirebaseCrashlytics.instance.recordError(
              details.exception,
              details.stack,
              fatal: false,
            );
          } else {
            FirebaseCrashlytics.instance.recordFlutterFatalError(details);
          }
        };

        PlatformDispatcher.instance.onError = (error, stack) {
          FirebaseCrashlytics.instance.recordError(
            error,
            stack,
            fatal: !isBenignError(error, stack),
          );
          return true;
        };
      }

      try {
        final RemoteController remoteController = RemoteController();
        await remoteController.initialize();
        App.run(remoteController);
      } catch (e) {
        log("Error initializing app: $e");
        App.run(RemoteController());
      }
    },
    (final error, final stackTrace) {
      log(
        "io_top_level_error: $error",
        error: error,
        stackTrace: stackTrace,
      );
      if (Firebase.apps.isEmpty) return;
      // Сюда, а не в PlatformDispatcher.onError, приходят необработанные
      // async-ошибки зоны — фильтр тот же.
      FirebaseCrashlytics.instance.recordError(
        error,
        stackTrace,
        fatal: !isBenignError(error, stackTrace),
      );
    },
  );
}
