import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:agro_employee_public/design_system/tokens/motion.dart';
import '../map_colors.dart';
import '../../../data/model/plantation/forme_map_model.dart';
import '../../../data/repository/app_repository_impl.dart';
import '../../../core/services/district_boundary_service.dart';
import '../../../core/utils/geo_utils.dart';

class PlantationMapViewVm extends ChangeNotifier {
  final AppRepositoryImpl _repo = AppRepositoryImpl();
  final int plantationId;

  GoogleMapController? mapController;
  bool isLoading = false;
  String? errorMessage;
  bool _requestFailed = false;

  RelatedPlantation? currentPlantation;
  List<RelatedPlantation> relatedPlantations = [];

  final Set<Polygon> polygons = {};
  final Set<Polyline> polylines = {};
  final Set<Circle> circles = {};
  final Set<Polygon> regionBoundaries = {}; // Границы области пользователя

  LatLng initialPosition = const LatLng(41.311081, 69.240562);

  bool _isDisposed = false;

  // На низком zoom связанные плантации (десятки на район) рисуются как
  // сплошная масса наложенных полигонов — тяжело для рендера и нечитаемо.
  // Тот же zoom-gate, что уже есть в create_map_page_vm.arePolygonsVisible.
  double _currentZoom = 14.0;
  static const double _polygonVisibilityZoom = 13.0;
  bool get arePolygonsVisible => _currentZoom >= _polygonVisibilityZoom;

  /// Мини-карта границы области не рисует — и не грузит их.
  final bool loadBoundaries;

  PlantationMapViewVm(this.plantationId, {this.loadBoundaries = true});

  void onCameraMove(CameraPosition position) {
    if (position.zoom == _currentZoom) return;
    final wasVisible = arePolygonsVisible;
    _currentZoom = position.zoom;
    if (wasVisible != arePolygonsVisible) {
      _safeNotifyListeners();
    }
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  void onMapCreated(GoogleMapController controller) {
    mapController = controller;
    // Контур пришёл раньше карты (из детали) — центрируем, когда она готова.
    if (currentPlantation != null) _centerMapOnCurrentPlantation();

    // Загружаем границы области пользователя
    if (loadBoundaries) loadRegionBoundaries();

    _safeNotifyListeners();
  }

  /// Загружает границы района пользователя на основе его district_id
  Future<void> loadRegionBoundaries() async {
    if (_isDisposed) return;

    try {
      // Получаем district_id и region_id из API
      final userInfoData = await _repo.getUserInfo();
      if (userInfoData == null) {
        debugPrint('❌ PlantationMapViewVm: getUserInfo returned null');
        return;
      }

      final userInfo = jsonDecode(userInfoData);
      final districtId = userInfo['district_id'] as int?;
      final regionId = userInfo['region_id'] as int?;

      if (districtId == null || districtId <= 0) {
        debugPrint('❌ PlantationMapViewVm: Invalid district_id: $districtId');
        return;
      }

      if (_isDisposed) return;

      debugPrint(
          '📊 PlantationMapViewVm: Loading boundaries for district_id: $districtId, region_id: $regionId');

      // Загружаем границы района (с fallback на область, если API не вернул данные)
      final boundaries = await DistrictBoundaryService.loadDistrictBoundaries(
        districtId,
        regionId: regionId,
      );

      if (_isDisposed) return;

      if (boundaries.isNotEmpty) {
        regionBoundaries.clear();
        regionBoundaries.addAll(boundaries);
        debugPrint(
            '✅ PlantationMapViewVm: Loaded ${boundaries.length} boundary polygons');
        _safeNotifyListeners();
      } else {
        debugPrint(
            '⚠️ PlantationMapViewVm: No boundaries loaded for district_id: $districtId');
      }
    } catch (e) {
      debugPrint(
          '❌ PlantationMapViewVm: Error loading district boundaries: $e');
    }
  }

  /// Инициализирует карту с координатами из детальной информации о плантации
  /// для немедленного отображения полигона
  void initializeFromDetailData(Map<String, dynamic> jsonData) {
    try {
      debugPrint("[PlantationMapViewVm] initializeFromDetailData called");
      debugPrint("[PlantationMapViewVm] jsonData keys: ${jsonData.keys}");

      if (jsonData['coordinates'] != null && jsonData['coordinates'] is List) {
        final coordinates = jsonData['coordinates'] as List<dynamic>;
        debugPrint(
            "[PlantationMapViewVm] Found ${coordinates.length} coordinates");

        if (coordinates.isEmpty) {
          debugPrint("[PlantationMapViewVm] Coordinates list is empty");
          return;
        }

        // Создаем RelatedPlantation из данных детальной информации
        final coords = <PlantationCoordinate>[];
        for (final coord in coordinates) {
          try {
            if (coord is Map<String, dynamic>) {
              final coordObj = PlantationCoordinate.fromJson(coord);
              coords.add(coordObj);
            }
          } catch (e) {
            debugPrint("[PlantationMapViewVm] Error parsing coordinate: $e");
          }
        }

        if (coords.isEmpty) {
          debugPrint("[PlantationMapViewVm] No valid coordinates parsed");
          return;
        }

        // Парсим is_checked и is_rejected с поддержкой разных типов
        final rawIsChecked = jsonData['is_checked'];
        final rawIsRejected = jsonData['is_rejected'];

        bool isChecked = false;
        bool isRejected = false;

        if (rawIsChecked != null) {
          if (rawIsChecked is bool) {
            isChecked = rawIsChecked;
          } else if (rawIsChecked is String) {
            isChecked = rawIsChecked.toLowerCase() == 'true';
          } else if (rawIsChecked is int) {
            isChecked = rawIsChecked != 0;
          }
        }

        if (rawIsRejected != null) {
          if (rawIsRejected is bool) {
            isRejected = rawIsRejected;
          } else if (rawIsRejected is String) {
            isRejected = rawIsRejected.toLowerCase() == 'true';
          } else if (rawIsRejected is int) {
            isRejected = rawIsRejected != 0;
          }
        }

        debugPrint(
            '[PlantationMapViewVm] Parsed plantation ${jsonData['id']}: isChecked=$rawIsChecked (parsed: $isChecked), isRejected=$rawIsRejected (parsed: $isRejected)');

        final plantation = RelatedPlantation(
          id: jsonData['id'] as int? ?? plantationId,
          name: jsonData['name'] as String?,
          isChecked: isChecked,
          isRejected: isRejected,
          coordinates: coords,
          // Нет значения — null: экран прячет плашку, а не пишет «0 ga».
          fertilityScore: (jsonData['fertility_score'] as num?)?.toDouble(),
          totalArea: (jsonData['total_area'] as num?)?.toDouble(),
        );

        currentPlantation = plantation;
        relatedPlantations = [plantation];
        // Контур уже есть — прежняя ошибка соседей больше не актуальна.
        errorMessage = null;

        debugPrint(
            "[PlantationMapViewVm] Initialized from detail data with ${coords.length} coordinates");
        debugPrint("[PlantationMapViewVm] Plantation ID: ${plantation.id}");

        _drawPlantationsOnMap();
        _centerMapOnCurrentPlantation();
      } else {
        debugPrint("[PlantationMapViewVm] No coordinates found in jsonData");
      }
    } catch (e, stackTrace) {
      debugPrint(
          "[PlantationMapViewVm] Error initializing from detail data: $e");
      debugPrint("[PlantationMapViewVm] Stack trace: $stackTrace");
    }
  }

  Future<void> loadRelatedPlantations() async {
    if (_isDisposed) return;

    isLoading = true;
    errorMessage = null;
    _requestFailed = false;
    _safeNotifyListeners();

    try {
      final loaded = await _loadFromRelatedEndpoint();
      if (_isDisposed) return;

      if (!loaded) {
        final fallbackLoaded = await _loadFromUserMap();
        if (_isDisposed) return;

        // Контур из детали уже на карте — ошибку соседей не показываем.
        if (!fallbackLoaded && currentPlantation == null) {
          // null от репозитория — запрос упал (сеть/сервер), а не «нет данных».
          errorMessage = _requestFailed
              ? "Xaritani yuklab bölmadi. Internetni tekşiring"
              : "Maʼlumotlar topilmadi";
        }
      }

      isLoading = false;
      _safeNotifyListeners();
    } catch (e) {
      if (_isDisposed) return;

      debugPrint("[PlantationMapViewVm] load error: $e");
      // Сеть репозиторий отдаёт как null; исключение здесь — ошибка разбора.
      if (currentPlantation == null) {
        errorMessage = "Xaritani körsatib bölmadi";
      }
      isLoading = false;
      _safeNotifyListeners();
    }
  }

  Future<bool> _loadFromRelatedEndpoint() async {
    debugPrint("[PlantationMapViewVm] Loading related map for $plantationId");
    final response = await _repo.getRelatedPlantationsMap(plantationId);
    if (response == null) {
      _requestFailed = true;
      return false;
    }

    final data = jsonDecode(response) as Map<String, dynamic>;
    final results = data['results'] as List<dynamic>? ?? [];
    debugPrint(
        "[PlantationMapViewVm] related-map results length: ${results.length}");
    if (results.isEmpty) return false;

    relatedPlantations = results
        .map((e) => RelatedPlantation.fromJson(e as Map<String, dynamic>))
        .toList();

    currentPlantation = relatedPlantations.firstWhere(
      (p) => p.id == plantationId,
      orElse: () => relatedPlantations.first,
    );

    debugPrint(
        "[PlantationMapViewVm] Related map loaded. Total: ${relatedPlantations.length}. Current: ${currentPlantation?.id}");
    debugPrint(
        "[PlantationMapViewVm] Current plantation coordinates: ${currentPlantation?.coordinates.length ?? 0}");

    _drawPlantationsOnMap();
    _centerMapOnCurrentPlantation();
    return true;
  }

  Future<bool> _loadFromUserMap() async {
    debugPrint(
        "[PlantationMapViewVm] Fallback to user plantations map for $plantationId");
    final response = await _repo.getUserPlantationsForMap();
    if (response == null) {
      _requestFailed = true;
      return false;
    }

    final plantations = formeMapModelFromJson(response);
    if (plantations.isEmpty) return false;

    FormeMapPlantation? current;
    for (final plantation in plantations) {
      if (plantation.id == plantationId) {
        current = plantation;
        break;
      }
    }

    if (current == null) return false;

    relatedPlantations =
        plantations.map((p) => RelatedPlantation.fromFormeMap(p)).toList();
    currentPlantation = RelatedPlantation.fromFormeMap(current);

    debugPrint(
        "[PlantationMapViewVm] Fallback map loaded. Current plantation id: ${currentPlantation?.id}");

    _drawPlantationsOnMap();
    _centerMapOnCurrentPlantation();
    return true;
  }

  void _drawPlantationsOnMap() {
    polygons.clear();
    polylines.clear();
    circles.clear();

    debugPrint(
        "[PlantationMapViewVm] Drawing ${relatedPlantations.length} plantations on map");

    for (final plantation in relatedPlantations) {
      if (plantation.coordinates.isEmpty) {
        continue;
      }

      final seen = <String>{};
      final points = <LatLng>[];
      for (final coord in plantation.coordinates) {
        final point = LatLng(coord.latitude, coord.longitude);
        final key =
            '${coord.latitude.toStringAsFixed(6)}_${coord.longitude.toStringAsFixed(6)}';
        if (seen.add(key)) {
          points.add(point);
        }
      }
      if (points.isEmpty) continue;

      final color = _getPlantationColor(plantation);
      final isCurrent = plantation.id == plantationId;

      if (points.length >= 3) {
        final polygonPoints = [...points];
        if (polygonPoints.first != polygonPoints.last) {
          polygonPoints.add(polygonPoints.first);
        }

        polygons.add(
          Polygon(
            polygonId: PolygonId('polygon_${plantation.id}'),
            points: polygonPoints,
            fillColor: isCurrent
                ? color.withValues(alpha: 0.35)
                : color.withValues(alpha: 0.2),
            // Обводка всегда цветом статуса, как и заливка — раньше
            // текущая плантация обводилась отдельным info-синим, из-за
            // чего получалась разноцветная путаница (залито оранжевым,
            // обведено синим). Выделение текущей — только толщиной линии.
            strokeColor: color,
            strokeWidth: isCurrent ? 4 : 2,
          ),
        );
      } else if (points.length == 2) {
        polylines.add(
          Polyline(
            polylineId: PolylineId('polyline_${plantation.id}'),
            points: points,
            color: color,
            width: isCurrent ? 4 : 2,
          ),
        );
      } else if (isCurrent) {
        circles.add(
          Circle(
            circleId: CircleId('circle_${plantation.id}'),
            center: points.first,
            fillColor: color.withValues(alpha: 0.25),
            strokeColor: color,
            strokeWidth: 4,
            radius: 25,
          ),
        );
      }
    }

    debugPrint(
        "[PlantationMapViewVm] Total polygons: ${polygons.length}, polylines: ${polylines.length}, circles: ${circles.length}");

    _safeNotifyListeners();
  }

  Color _getPlantationColor(RelatedPlantation plantation) {
    if (plantation.isChecked == true) return MapColors.approved;
    if (plantation.isRejected == true) return MapColors.rejected;
    // Если оба false - значит на модерации (Ko'rib chiqilmoqda)
    return MapColors.pending;
  }

  void _centerMapOnCurrentPlantation() {
    if (currentPlantation == null || currentPlantation!.coordinates.isEmpty) {
      debugPrint(
          "[PlantationMapViewVm] Cannot center map: currentPlantation is null or has no coordinates");
      return;
    }

    final coords = currentPlantation!.coordinates;
    debugPrint(
        "[PlantationMapViewVm] Centering map on ${coords.length} coordinates");

    double minLat = coords.first.latitude;
    double maxLat = coords.first.latitude;
    double minLng = coords.first.longitude;
    double maxLng = coords.first.longitude;

    for (final coord in coords) {
      if (coord.latitude < minLat) minLat = coord.latitude;
      if (coord.latitude > maxLat) maxLat = coord.latitude;
      if (coord.longitude < minLng) minLng = coord.longitude;
      if (coord.longitude > maxLng) maxLng = coord.longitude;
    }

    final center = LatLng(
      (minLat + maxLat) / 2,
      (minLng + maxLng) / 2,
    );

    // Обновляем initialPosition сразу для немедленного отображения
    initialPosition = center;
    _safeNotifyListeners();

    final bounds = LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );

    // Центрируем карту после небольшой задержки, чтобы карта успела инициализироваться
    Future.delayed(AppMotion.slow, () async {
      // Страницу могли закрыть за эти 400 мс — контроллер уже мёртв.
      if (_isDisposed) return;
      if (mapController == null) {
        debugPrint(
            "[PlantationMapViewVm] Map controller is null, cannot center");
        return;
      }

      debugPrint("[PlantationMapViewVm] Animating camera to center");

      final singlePoint =
          (maxLat - minLat).abs() < 0.0001 && (maxLng - minLng).abs() < 0.0001;
      try {
        // Одна точка — зум, несколько — bounds. Виджет карты мог смениться
        // заглушкой: animateCamera бросает StateError синхронно.
        await mapController?.animateCamera(singlePoint
            ? CameraUpdate.newLatLngZoom(center, 17)
            : CameraUpdate.newLatLngBounds(bounds, 80));
      } catch (e) {
        debugPrint("[PlantationMapViewVm] animateCamera failed: $e");
      }
    });
  }

  double calculatePerimeter(List<PlantationCoordinate> coordinates) {
    if (coordinates.length < 2) return 0.0;

    double perimeter = 0.0;
    for (int i = 0; i < coordinates.length - 1; i++) {
      perimeter += _calculateDistance(
        LatLng(coordinates[i].latitude, coordinates[i].longitude),
        LatLng(coordinates[i + 1].latitude, coordinates[i + 1].longitude),
      );
    }

    // Close the loop
    if (coordinates.isNotEmpty) {
      perimeter += _calculateDistance(
        LatLng(coordinates.last.latitude, coordinates.last.longitude),
        LatLng(coordinates.first.latitude, coordinates.first.longitude),
      );
    }

    return perimeter;
  }

  double _calculateDistance(LatLng start, LatLng end) =>
      GeoUtils.haversineMeters(
          start.latitude, start.longitude, end.latitude, end.longitude);

  // Контроллер освобождает сам виджет GoogleMap; VM — провайдер
  // (ChangeNotifierProvider зовёт dispose ровно один раз).
  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

class RelatedPlantation {
  final int id;
  final String? name;
  final bool? isChecked;
  final bool? isRejected;
  final List<PlantationCoordinate> coordinates;
  final double? fertilityScore;
  final double? totalArea;

  RelatedPlantation({
    required this.id,
    this.name,
    this.isChecked,
    this.isRejected,
    required this.coordinates,
    this.fertilityScore,
    this.totalArea,
  });

  factory RelatedPlantation.fromJson(Map<String, dynamic> json) {
    final coordsList = json['coordinates'] as List<dynamic>? ?? [];
    return RelatedPlantation(
      id: json['id'] as int,
      name: json['name'] as String?,
      isChecked: json['is_checked'] as bool?,
      isRejected: json['is_rejected'] as bool?,
      coordinates: coordsList
          .map((e) => PlantationCoordinate.fromJson(e as Map<String, dynamic>))
          .toList(),
      fertilityScore: (json['fertility_score'] as num?)?.toDouble(),
      totalArea: (json['total_area'] as num?)?.toDouble(),
    );
  }

  factory RelatedPlantation.fromFormeMap(FormeMapPlantation plantation) {
    return RelatedPlantation(
      id: plantation.id,
      name: plantation.farmerName,
      isChecked: plantation.isChecked,
      isRejected: false,
      coordinates: plantation.coordinates
          .asMap()
          .entries
          .map(
            (entry) => PlantationCoordinate(
              id: entry.key,
              latitude: entry.value.latitude,
              longitude: entry.value.longitude,
            ),
          )
          .toList(),
      fertilityScore: null,
      totalArea: plantation.totalArea,
    );
  }
}

class PlantationCoordinate {
  final int id;
  final double latitude;
  final double longitude;

  PlantationCoordinate({
    required this.id,
    required this.latitude,
    required this.longitude,
  });

  factory PlantationCoordinate.fromJson(Map<String, dynamic> json) {
    return PlantationCoordinate(
      id: json['id'] as int,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
    );
  }
}
