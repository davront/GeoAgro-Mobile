import 'dart:developer';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// Сервис для проверки и запроса разрешений приложения
class PermissionsService {
  static final PermissionsService _instance = PermissionsService._internal();
  factory PermissionsService() => _instance;
  PermissionsService._internal();

  /// Системные настройки приложения: туда, если разрешение отклонено
  /// навсегда. Камеру и галерею запрашивает сам image_picker; без
  /// permission_handler их статус не узнать, отдельных проверок нет.
  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  /// Проверить разрешение на геолокацию
  Future<bool> checkLocationPermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return false;
      }

      final permission = await Geolocator.checkPermission();
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (e) {
      log('Error checking location permission: $e');
      return false;
    }
  }

  /// Запросить разрешение на геолокацию
  Future<bool> requestLocationPermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        // Открываем настройки геолокации
        await Geolocator.openLocationSettings();
        return false;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        permission = await Geolocator.requestPermission();
      }

      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (e) {
      log('Error requesting location permission: $e');
      return false;
    }
  }

  /// Проверить разрешение на уведомления
  Future<bool> checkNotificationPermission() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (e) {
      log('Error checking notification permission: $e');
      return false;
    }
  }

  /// Запросить разрешение на уведомления
  Future<bool> requestNotificationPermission() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (e) {
      log('Error requesting notification permission: $e');
      return false;
    }
  }

  /// Получить статус всех разрешений
  Future<Map<String, bool>> getAllPermissionsStatus() async {
    return {
      'location': await checkLocationPermission(),
      'notifications': await checkNotificationPermission(),
    };
  }
}
