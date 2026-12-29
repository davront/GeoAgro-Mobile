import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../../localization/app_strings.dart';
import '../storage/app_storage.dart';
import 'geo_utils.dart';

/// GPS + limit_km для «на месте»: joyida-edit и сдача задачи с плантацией.
/// Fail-closed: нет permission / mock / таймаут → нельзя.
class PlantationLocationGuard {
  const PlantationLocationGuard._();

  /// Текущая точка. null — нет доступа, GPS выключен, mock или таймаут.
  static Future<Map<String, double>?> currentUserLocation() async =>
      (await locate()).point;

  /// Точка или причина, почему её нет. Просит разрешение, если не дано.
  /// 30 с: холодный GPS-фикс (high) в поле без интернета идёт дольше 15 с;
  /// экран правки на это время показывает «GPS signal qidirilmoqda».
  static Future<LocationResult> locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult.problem(
            "GPS öçirilgan. Joylaşuvni yoqing va qayta urinib köring",
            serviceOff: true);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult.problem(
            "Joylaşuvga ruxsat berilmagan. Ilova sozlamalarida ruxsat bering",
            deniedForever: true);
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return const LocationResult.problem(
            "Joylaşuvga ruxsat bering va qayta urinib köring");
      }
      // high — настоящий GPS. На medium Android без недавнего GPS-фикса
      // отдаёт точку по вышкам: в поле ошибка 1–3 км, и правка из списка
      // упиралась в «1 km radiusida emassiz», хотя человек у плантации.
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 30),
        ),
      );
      // Mock location (Developer Options / fake GPS) — не настоящая точка.
      if (pos.isMocked) {
        return const LocationResult.problem(
            "Soxta joylaşuv aniqlandi. Haqiqiy GPS bilan qayta urinib köring");
      }
      return LocationResult.point(
          {"latitude": pos.latitude, "longitude": pos.longitude});
    } catch (e) {
      debugPrint('PlantationLocationGuard: location unavailable: $e');
      return const LocationResult.problem(null);
    }
  }

  /// Участок плантации (GA-32) рисуют только находясь у неё: тот же
  /// `limit_km` от контура, что у «joyida». null — можно рисовать.
  /// [userLoc] null и [locate] — точка берётся из GPS.
  static Future<String?> checkCanDrawSubArea(
    List<(double, double)> contour, {
    Map<String, double>? userLoc,
    bool locate = true,
  }) async {
    if (contour.length < 3) {
      return "Plantatsiya çegarasi yöq — avval çegarani çizing";
    }
    if (userLoc == null && locate) {
      final r = await PlantationLocationGuard.locate();
      if (r.point == null && r.problem != null) return r.problem;
      userLoc = r.point;
    }
    return checkNearPolygon(userLoc, contour,
        tooFarMessage: "Plantatsiya yonida çiziş mumkin");
  }

  /// null — можно продолжать; иначе текст ошибки для пользователя.
  ///
  /// [polygon] — список (lat, lng). Меньше 3 точек → нет координат.
  static Future<String?> checkNearPolygon(
    Map<String, double>? userLoc,
    List<(double, double)> polygon, {
    String? tooFarMessage,
  }) async {
    if (polygon.length < 3) {
      return AppStrings.taskPlantationNoCoords;
    }

    if (userLoc == null) {
      return AppStrings.taskLocationUnavailable;
    }

    final lat = userLoc["latitude"];
    final lng = userLoc["longitude"];
    if (lat == null || lng == null) {
      return AppStrings.taskLocationUnavailable;
    }

    if (GeoUtils.isPointInPolygon(lat, lng, polygon)) return null;

    final minDistance = GeoUtils.minDistanceToPolygon(lat, lng, polygon);
    final limitKm =
        await AppStorage.$readDouble(key: StorageKey.limitKm) ?? 1.0;
    final limitMeters = limitKm * 1000;

    if (minDistance > limitMeters) {
      if (tooFarMessage != null) return tooFarMessage;
      final limitLabel = limitKm.truncateToDouble() == limitKm
          ? limitKm.toStringAsFixed(0)
          : limitKm.toStringAsFixed(1);
      return AppStrings.taskTooFarFromPlantation(limitLabel);
    }
    return null;
  }
}

/// Чистые правила сдачи задачи с плантацией (без GPS I/O) — для тестов и VM.
class TaskSubmitGate {
  const TaskSubmitGate._();

  /// Плантация всё ещё отклонена — сначала joyida + повторная модерация.
  ///
  /// Fail-closed: `null` (флаг неизвестен) тоже блокирует сдачу.
  static String? rejectIfPlantationStillRejected({required bool? isRejected}) {
    if (isRejected != false) return AppStrings.taskMustResubmitPlantation;
    return null;
  }

  /// Полигон для проверки GPS из списка координат с nullable lat/lng.
  static List<(double, double)> polygonFromNullablePairs(
      Iterable<(double?, double?)> coords) {
    return coords
        .where((p) => p.$1 != null && p.$2 != null)
        .map((p) => (p.$1!, p.$2!))
        .toList();
  }
}

/// Результат [PlantationLocationGuard.locate]: точка или причина её
/// отсутствия ([problem] null — общая ошибка, например таймаут).
class LocationResult {
  const LocationResult.point(Map<String, double> this.point)
      : problem = null,
        serviceOff = false,
        deniedForever = false;
  const LocationResult.problem(this.problem,
      {this.serviceOff = false, this.deniedForever = false})
      : point = null;

  final Map<String, double>? point;
  final String? problem;
  final bool serviceOff;
  final bool deniedForever;
}
