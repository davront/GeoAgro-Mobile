import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';

import 'setup.dart';
import '../storage/app_storage.dart';

// class RemoteController extends ChangeNotifier {
//   bool _isBlocked;
//   bool get isBlocked => _isBlocked;

//   final FirebaseRemoteConfig _remoteConfig = FirebaseRemoteConfig.instance;

//   RemoteController() : _isBlocked = isBloc {
//     log("RemoteController initialized");
//     _initializeRemoteConfig();
//   }

//   Future<void> _initializeRemoteConfig() async {
//     try {
//       await _remoteConfig.setConfigSettings(RemoteConfigSettings(
//         fetchTimeout: const Duration(seconds: 15), // Serverga ulanish timeout
//         minimumFetchInterval: const Duration(seconds: 5), // Yangilanish uchun interval
//       ));

//       // Set default values for Remote Config
//       await _remoteConfig.setDefaults({'isBlocked': isBloc});
//       log("Remote Config defaults set");

//       // Fetch and activate values
//       await fetchAndActivate();

//       // Listen for Remote Config updates
//       _remoteConfig.onConfigUpdated.listen((_) async {
//         log("Remote Config updated");
//         await fetchAndActivate();
//       });
//     } catch (e) {
//       log("Error initializing Remote Config: $e");
//     }
//   }

//   Future<void> fetchAndActivate() async {
//     try {
//       bool updated = await _remoteConfig.fetchAndActivate();
//       log("Remote Config activated: $updated");

//       // Update local state
//       _isBlocked = _remoteConfig.getBool('isBlocked');
//       await AppStorage.$writeBool(key: StorageKey.isBlocked, value: _isBlocked);
//       log("IsBlocked updated: $_isBlocked");

//       notifyListeners();
//     } catch (e) {
//       log("Error fetching Remote Config: $e");
//     }
//   }
// }

/// [Chat Version]
class RemoteController extends ChangeNotifier {
  bool _isBlocked;
  bool get isBlocked => _isBlocked;

  String _latestVersion = '';
  String get latestVersion => _latestVersion;

  String _apkDownloadUrl = '';
  String get apkDownloadUrl => _apkDownloadUrl;

  /// SHA-256 (hex) APK по [apkDownloadUrl]. Что делать при пустом —
  /// решает UpdateRequiredDialog.
  String _apkSha256 = '';
  String get apkSha256 => _apkSha256;

  // late: без Firebase (initializeApp упал) instance бросает — пусть внутри
  // try в initialize/fetchAndActivate, а не в конструкторе, иначе не стартуем.
  late final FirebaseRemoteConfig _remoteConfig = FirebaseRemoteConfig.instance;

  RemoteController() : _isBlocked = isBloc {
    initialize();
  }

  bool _initialized = false;

  Future<void> initialize() async {
    // Зовут и конструктор, и runner — вторая подписка не нужна.
    if (_initialized) return;
    _initialized = true;
    try {
      await _remoteConfig.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10), // Уменьшили timeout
        minimumFetchInterval: const Duration(minutes: 5), // Увеличили интервал
      ));

      await _remoteConfig.setDefaults({
        'isBlocked': isBloc,
        'latest_app_version': '',
        'apk_download_url': '',
        'apk_sha256': '',
      });
      log("Remote Config defaults set");

      // Неблокирующий вызов fetchAndActivate
      // Ошибки ловит сам fetchAndActivate — пользователю не показываем.
      fetchAndActivate();

      // Dinamik o'zgarishlarni kuzatish
      _remoteConfig.onConfigUpdated.listen((_) async {
        log("Remote Config updated");
        await fetchAndActivate();
      }, onError: (Object e) {
        // Без onError обрыв realtime-канала уходил в зону как fatal.
        log("Remote Config realtime error: $e");
      });
    } catch (e) {
      log("Error initializing Remote Config: $e");
      // Блокировку не снимаем: остаётся последнее известное значение (isBloc).
    }
  }

  /// false — конфиг получить не удалось (сеть, таймаут): значения,
  /// включая блокировку, остались прежними.
  Future<bool> fetchAndActivate() async {
    try {
      bool updated = await _remoteConfig.fetchAndActivate();
      log("Remote Config activated: $updated");

      _isBlocked = _remoteConfig.getBool('isBlocked');
      log("IsBlocked updated: $_isBlocked");
      await AppStorage.$writeBool(key: StorageKey.isBlocked, value: _isBlocked);

      _readUpdateValues();
      log("Latest version from Remote Config: $_latestVersion");

      notifyListeners();
      return true;
    } catch (e) {
      log("Error fetching Remote Config: $e");
      // Сбой сети/таймаут не должен снимать блокировку — оставляем
      // последнее известное значение. Данные обновления берём из ранее
      // активированного конфига, иначе обязательный диалог без ссылки.
      try {
        _readUpdateValues();
        notifyListeners();
      } catch (_) {}
      return false;
    }
  }

  void _readUpdateValues() {
    _latestVersion = _remoteConfig.getString('latest_app_version');
    _apkDownloadUrl = _remoteConfig.getString('apk_download_url');
    _apkSha256 = _remoteConfig.getString('apk_sha256');
  }
}
