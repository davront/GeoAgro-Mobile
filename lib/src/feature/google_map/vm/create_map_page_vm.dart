// create_map_page_vm.dart
import 'dart:math';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'dart:async';
import 'dart:convert';

import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/utils/geo_utils.dart';
import '../../../core/utils/marker_icon_utils.dart';
import '../../../data/model/plantation/new_plantation_model.dart';
import '../../../data/model/plantation/forme_map_model.dart';
import '../../../data/model/plantation/nearby_plantation_model.dart';
import '../../../data/repository/app_repository_impl.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/services/district_boundary_service.dart';

import 'package:agro_employee_public/design_system/components/controls.dart'
    show AppStatus;
import '../map_colors.dart';
import '../map_geometry.dart';
import '../sub_area_request.dart';

/// Почему нет GPS-фикса: служба выключена, нет разрешения или запрет навсегда.
enum LocationProblem { serviceDisabled, denied, deniedForever }

class CreateMapPageVm extends ChangeNotifier {
  final AppRepositoryImpl _appRepositoryImpl = AppRepositoryImpl();

  GoogleMapController? mapController;
  final LatLng uzbLatLng =
      const LatLng(41.311081, 69.240562); // Default location

  bool isLoading = false; // Ma'lumot yuklanayotgan holat
  LatLng? currentLocation; // Foydalanuvchi turgan joy
  bool isLocationPermissionGranted = false; // Lokatsiya ruxsatlari
  LocationProblem? locationProblem;

  /// GPS не ответил за [_locationTimeout] — экран предлагает повторить.
  bool locationTimedOut = false;
  static const _locationTimeout = Duration(seconds: 15);

  // Geolocator.Position.isMocked — true, agar joylashuv mock location
  // provider (Developer Options yoki fake GPS ilova) orqali berilgan
  // bo'lsa. GPS antifraud (limit_km tekshiruvi) faqat haqiqiy koordinata
  // uchun ma'noga ega — mock bo'lsa, foydalanuvchi istalgan nuqtani
  // "haqiqiy joylashuv" sifatida yubora oladi.
  bool isMockedLocation = false;

  final Set<Polyline> polylines = {};
  final Set<Polygon> polygons = {};
  final Set<Marker> markers = {};
  final Set<Polygon> nearbyPolygons = {}; // Polygons for nearby plantations
  final Set<Polygon> regionBoundaries = {}; // Границы области пользователя

  BitmapDescriptor? userArrowIcon;
  double userHeading = 0.0;
  StreamSubscription<Position>? _positionStreamSub;

  List<FormeMapPlantation> userPlantations = [];
  bool isLoadingNearby = false;

  /// Соседние плантации не загрузились — проверка наложения невозможна.
  bool nearbyLoadFailed = false;

  // Лимит координат в метрах (дефолт 1000м = 1км)
  double _limitKm = 1.0;
  double get limitKm => _limitKm;

  // Cluster manager (native google_maps_flutter)
  static const String _plantationClusterId = 'plantations_cluster';
  late final Set<ClusterManager> clusterManagers = {
    ClusterManager(
      clusterManagerId: const ClusterManagerId(_plantationClusterId),
      onClusterTap: onClusterTap,
    ),
  };
  double _currentZoom = 10.0;
  static const double _polygonVisibilityZoom = 13.0;
  bool get arePolygonsVisible => _currentZoom >= _polygonVisibilityZoom;

  // Состояние для диалога с информацией о плантации
  FormeMapPlantation? selectedPlantation;
  bool showPlantationDialog = false;

  // Состояние точечного рисования
  List<LatLng> drawingPoints = [];
  List<double> segmentDistances = []; // Расстояния между точками
  LatLng? centerPoint; // Центральная точка для рисования

  // Кэш номерованных иконок вершин полигона (ключ — номер точки, 1-based).
  // Генерация PNG на каждый drag была бы расточительна — точка меняет
  // позицию, не номер, поэтому одна и та же иконка переиспользуется.
  final Map<int, BitmapDescriptor> _vertexIconCache = {};

  double calculateDistance(LatLng start, LatLng end) =>
      GeoUtils.haversineMeters(
          start.latitude, start.longitude, end.latitude, end.longitude);

  double findMinimumDistance(
          List<LatLng> coordinates, LatLng currentLocation) =>
      GeoUtils.minDistanceToPolygon(
        currentLocation.latitude,
        currentLocation.longitude,
        coordinates.map((p) => (p.latitude, p.longitude)).toList(),
      );

  // Функция для расчёта площади полигона в квадратных метрах
  /// Площадь в м² — та же формула, что у участков (map_geometry).
  double calculatePolygonArea(List<LatLng> points) =>
      polygonAreaHa(points) * 10000;

  void _setLoading(bool value) {
    isLoading = value;
    _safeNotifyListeners();
  }

  Future<void> loadUserArrowIcon() async {
    if (userArrowIcon != null) {
      return;
    }

    try {
      // Генерируем стрелку canvas'ом (MarkerIconUtils.createUserArrowIcon),
      // не грузим из assets/images/user_arrow.png — тот файл оказался
      // битым (1 байт, не валидный PNG), из-за чего декодирование не
      // падало на Dart-стороне (BitmapDescriptor.bytes не валидирует
      // содержимое), а крашило всё приложение глубоко в нативном слое
      // Google Maps при рендере маркера, необрабатываемо из этого catch.
      userArrowIcon = await MarkerIconUtils.createUserArrowIcon();
    } catch (e) {
      debugPrint('Failed to load custom user arrow icon: $e');
      userArrowIcon =
          BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure);
    }
  }

  bool get isPositionStreamActive => _positionStreamSub != null;

  Future<void> startUserHeadingUpdates() async {
    try {
      await loadUserArrowIcon();
      if (_isDisposed) return;

      _positionStreamSub?.cancel();
      _positionStreamSub = Geolocator.getPositionStream(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.best),
      ).listen(
        (position) {
          if (position.heading >= 0) {
            userHeading = position.heading;
          }
          // Антифрод смотрит на последнюю точку — флаг mock тоже с неё.
          isMockedLocation = position.isMocked;
          currentLocation = LatLng(position.latitude, position.longitude);
          _updateUserArrowMarker();
          _safeNotifyListeners();
        },
        onError: (e) {
          debugPrint('Position stream error: $e');
          _positionStreamSub?.cancel();
          _positionStreamSub = null;
        },
        cancelOnError: true,
      );
    } catch (e) {
      // Если не удалось запустить поток местоположения, используем разовое получение
      if (currentLocation == null) await getCurrentLocation();
    }
  }

  LatLng? _lastArrowMarkerPosition;
  double? _lastArrowMarkerHeading;

  void _updateUserArrowMarker() {
    if (currentLocation == null || userArrowIcon == null) {
      return;
    }

    // GPS-стрим на LocationAccuracy.best может тикать по многу раз в
    // секунду — пересоздавать маркер (removeWhere+add с тем же markerId)
    // на каждый tick создаёт гонку с открытым InfoWindow этого же
    // маркера: google_maps_flutter внутренне зовёт hideInfoWindow на уже
    // удалённый экземпляр и падает с "Invalid markerId" глубоко в
    // нативном слое, необрабатываемо из Dart. Пересоздаём только когда
    // позиция/поворот реально заметно изменились.
    final last = _lastArrowMarkerPosition;
    final headingChanged = _lastArrowMarkerHeading == null ||
        (userHeading - _lastArrowMarkerHeading!).abs() > 3;
    final positionChanged = last == null ||
        GeoUtils.haversineMeters(last.latitude, last.longitude,
                currentLocation!.latitude, currentLocation!.longitude) >
            1;
    if (!headingChanged && !positionChanged) {
      return;
    }
    _lastArrowMarkerPosition = currentLocation;
    _lastArrowMarkerHeading = userHeading;

    markers
        .removeWhere((marker) => marker.markerId.value == 'current_location');
    markers.add(
      Marker(
        markerId: const MarkerId('current_location'),
        position: currentLocation!,
        icon: userArrowIcon!,
        rotation: userHeading,
        anchor: const Offset(0.5, 0.5),
        infoWindow: const InfoWindow(title: 'Siz şu yerdasiz'),
      ),
    );
  }

  bool _isDisposed = false;

  /// Безопасный вызов notifyListeners — не вызывает после dispose
  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _positionStreamSub?.cancel();
    _nearbyDebounce?.cancel();
    super.dispose();
  }

  /// Режим участка (GA-32): рисуют внутри контура плантации, без
  /// соседей, GPS-проверок и выбора фермера. null — рисование контура.
  SubAreaRequest? subArea;

  /// Где открывается карта: участок — центр контура (без GPS), контур —
  /// пользователь или вся страна.
  CameraPosition get initialCamera {
    final contour = subArea?.contour ?? contourInitial ?? const <LatLng>[];
    if (contour.isEmpty) {
      return CameraPosition(target: currentLocation ?? uzbLatLng, zoom: 10);
    }
    var minLat = contour.first.latitude, maxLat = minLat;
    var minLng = contour.first.longitude, maxLng = minLng;
    for (final p in contour) {
      minLat = min(minLat, p.latitude);
      maxLat = max(maxLat, p.latitude);
      minLng = min(minLng, p.longitude);
      maxLng = max(maxLng, p.longitude);
    }
    return CameraPosition(
      target: LatLng((minLat + maxLat) / 2, (minLng + maxLng) / 2),
      zoom: 17,
    );
  }

  /// Точку можно ставить: контуру нужен GPS-фикс (иначе не пройдёт
  /// проверку расстояния), участок рисуют внутри подтверждённого контура.
  bool get canAddPoint => currentLocation != null || subArea != null;

  /// Есть что терять при выходе: точки, а в режиме участка — только если
  /// они отличаются от прежнего рисунка («Qayta çiziş» без правок).
  bool get hasUnsavedPoints {
    final initial = subArea?.initial ?? contourInitial;
    if (initial == null) return drawingPoints.isNotEmpty;
    return !listEquals(drawingPoints, initial);
  }

  /// Перерисовка контура при правке: id плантации (она не сосед самой себе)
  /// и прежний контур — с него начинают. null — новая плантация.
  int? editingPlantationId;
  List<LatLng>? contourInitial;

  void configureContourEdit(
      {required int plantationId, required List<LatLng> contour}) {
    editingPlantationId = plantationId;
    contourInitial = List.unmodifiable(contour);
    drawingPoints = List<LatLng>.of(contour);
    segmentDistances = [
      for (var i = 1; i < drawingPoints.length; i++)
        calculateDistance(drawingPoints[i - 1], drawingPoints[i]),
    ];
  }

  /// Граница плантации и уже нарисованные участки — фон для режима участка.
  final Set<Polygon> subAreaContext = {};

  static Color subAreaColor(SubAreaKind kind) => switch (kind) {
        SubAreaKind.fruit => MapColors.subFruit,
        SubAreaKind.empty => MapColors.subEmpty,
        SubAreaKind.notUsable => MapColors.subNotUsable,
      };

  void configureSubArea(SubAreaRequest request) {
    subArea = request;
    subAreaContext
      ..clear()
      ..add(Polygon(
        polygonId: const PolygonId('sub_contour'),
        points: request.contour,
        strokeColor: MapColors.contour,
        strokeWidth: 3,
        fillColor: Colors.transparent,
        zIndex: 0,
      ));
    for (var i = 0; i < request.others.length; i++) {
      final (kind, points) = request.others[i];
      final color = subAreaColor(kind);
      subAreaContext.add(Polygon(
        polygonId: PolygonId('sub_other_$i'),
        points: points,
        strokeColor: color,
        strokeWidth: 2,
        fillColor: color.withValues(alpha: 0.3),
        zIndex: 1,
      ));
    }
    drawingPoints = List<LatLng>.of(request.initial ?? const []);
    segmentDistances = [
      for (var i = 1; i < drawingPoints.length; i++)
        calculateDistance(drawingPoints[i - 1], drawingPoints[i]),
    ];
  }

  void _fitContour(List<LatLng> contour) {
    if (contour.isEmpty) return;
    var minLat = contour.first.latitude, maxLat = minLat;
    var minLng = contour.first.longitude, maxLng = minLng;
    for (final p in contour) {
      minLat = min(minLat, p.latitude);
      maxLat = max(maxLat, p.latitude);
      minLng = min(minLng, p.longitude);
      maxLng = max(maxLng, p.longitude);
    }
    // Ждём раскладку карты: newLatLngBounds до неё бросает исключение.
    // Не вышло — карта и так открыта на контуре ([initialCamera]).
    Future.delayed(const Duration(milliseconds: 300), () async {
      if (_isDisposed) return;
      try {
        await mapController?.animateCamera(CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(minLat, minLng),
            northeast: LatLng(maxLat, maxLng),
          ),
          60,
        ));
      } catch (_) {}
    });
  }

  void onMapCreated(GoogleMapController controller) {
    mapController = controller;
    final sub = subArea;
    if (sub != null) {
      // Карта открывается на плантации, а не на GPS.
      _updateDrawingElements();
      _fitContour(sub.contour);
      _safeNotifyListeners();
      return;
    }

    // Очищаем список плантаций
    nearbyPolygons.clear();
    userPlantations.clear();

    // Устанавливаем центральную точку на текущее местоположение или дефолтное
    if (currentLocation != null) {
      centerPoint = currentLocation;
    } else {
      centerPoint = uzbLatLng;
    }

    // Инициализируем маркеры
    _updatePolygonMarkers();

    // Запускаем обновление местоположения пользователя
    startUserHeadingUpdates();

    // Загружаем плантации пользователя
    loadNearbyPlantations();

    // Загружаем границы области пользователя
    loadRegionBoundaries();

    // Правка контура: прежние точки на карте, камера — на плантации.
    final initial = contourInitial;
    if (initial != null) {
      _updateDrawingElements();
      _fitContour(initial);
    }

    _safeNotifyListeners();
  }

  /// Контур рисуют на уже открытой карте «рядом»: своей карты нет. Камера —
  /// где её оставили; соседи, уже показанные там, видны сразу (точность
  /// неизвестна — для прилипания и проверки их перезагрузит [onMapCreated]).
  void attachMap(
    GoogleMapController controller, {
    CameraPosition? camera,
    Iterable<NearbyPlantation> neighbours = const [],
  }) {
    if (camera != null) {
      _cameraTarget = camera.target;
      _currentZoom = camera.zoom;
    }
    onMapCreated(controller);
    mergeNearby(neighbours, double.infinity);
  }

  /// Загружает границы района пользователя на основе его district_id
  Future<void> loadRegionBoundaries() async {
    final boundaries = await DistrictBoundaryService.loadForCurrentUser();
    if (boundaries.isEmpty) return;
    regionBoundaries
      ..clear()
      ..addAll(boundaries);
    _safeNotifyListeners();
  }

  /// Соседи — все плантации из `nearby/map` (GA-33), не только свой район:
  /// контур на границе районов тоже проверяется на наложение. Видимая
  /// область догружается после каждого движения карты, загруженное
  /// копится — проверка видит всё, что уже показывалось.
  final Map<int, FormeMapPlantation> _knownPlantations = {};

  /// Сторона области (м), с которой пришёл контур соседа: бэк упрощает
  /// его на ≈1/1000 стороны. Грубый контур точный не затирает.
  final Map<int, double> _knownSide = {};

  /// Прилипаем только к контурам из области ≤400 м: упрощение ≤0,4 м —
  /// в пределах допуска наложения (0,5 м) финальной проверки.
  static const double _snapMaxSideMeters = 400;

  /// Сдвинули карту, пока грузились соседи, — догрузить после.
  bool _reloadNearby = false;

  Future<void> loadNearbyPlantations() async {
    final controller = mapController;
    if (controller == null || subArea != null) return;
    if (isLoadingNearby) {
      _reloadNearby = true;
      return;
    }
    final LatLngBounds bounds;
    try {
      bounds = await controller.getVisibleRegion();
    } catch (_) {
      return; // карта уже закрыта
    }
    final sw = bounds.southwest;
    final ne = bounds.northeast;
    // Мельче зума ~11 бэк отвечает 400: соседей не грузим, не ошибка.
    if (!NearbyBounds.withinLimit(
        sw.latitude, sw.longitude, ne.latitude, ne.longitude)) {
      return;
    }
    isLoadingNearby = true;
    _safeNotifyListeners();
    final ok = await _fetchNearby(
        sw.latitude, sw.longitude, ne.latitude, ne.longitude);
    nearbyLoadFailed = !ok;
    isLoadingNearby = false;
    _safeNotifyListeners();
    if (_reloadNearby && !_isDisposed) {
      _reloadNearby = false;
      await loadNearbyPlantations();
    }
  }

  /// Перед «Keyingi»: свежие соседи вокруг нарисованного контура с запасом
  /// ~100 м — проверка не зависит от того, куда двигали карту. Маленькая
  /// область — упрощение контуров бэком (≈1/1000 стороны) в пределах
  /// допуска наложения. false — проверить не удалось (нет сети и т.п.).
  Future<bool> loadNearbyAroundDrawing() async {
    if (drawingPoints.length < 3) return true;
    const pad = 0.001; // ≈100 м
    var minLat = drawingPoints.first.latitude, maxLat = minLat;
    var minLng = drawingPoints.first.longitude, maxLng = minLng;
    for (final p in drawingPoints) {
      minLat = min(minLat, p.latitude);
      maxLat = max(maxLat, p.latitude);
      minLng = min(minLng, p.longitude);
      maxLng = max(maxLng, p.longitude);
    }
    return _fetchNearby(minLat - pad, minLng - pad, maxLat + pad, maxLng + pad);
  }

  Future<bool> _fetchNearby(
      double minLat, double minLng, double maxLat, double maxLng) async {
    try {
      final data = await _appRepositoryImpl.getNearbyPlantationsMap({
        'min_lat': minLat,
        'min_lng': minLng,
        'max_lat': maxLat,
        'max_lng': maxLng,
      });
      if (data == null) return false;
      final response = NearbyMapResponse.fromJson(jsonDecode(data));
      // Больше 500 в области — контуров нет, наложение не проверить.
      if (response.tooMany) return false;
      final midLat = (minLat + maxLat) / 2;
      mergeNearby(
        response.results,
        max(GeoUtils.haversineMeters(midLat, minLng, midLat, maxLng),
            GeoUtils.haversineMeters(minLat, minLng, maxLat, minLng)),
      );
      return true;
    } catch (e) {
      debugPrint('Error loading nearby plantations: $e');
      return false;
    }
  }

  /// Соседи из области со стороной [sideMeters]: контур заменяется, только
  /// если новый не грубее известного.
  @visibleForTesting
  void mergeNearby(Iterable<NearbyPlantation> results, double sideMeters) {
    for (final p in results) {
      if (p.coordinates.length < 3 || p.id == editingPlantationId) continue;
      final known = _knownSide[p.id];
      if (known != null && known < sideMeters) continue;
      _knownPlantations[p.id] = _fromNearby(p);
      _knownSide[p.id] = sideMeters;
    }
    userPlantations = _knownPlantations.values.toList();
    _updateUserPlantationsPolygons();
  }

  /// Контуры соседей, к которым можно прилипать (см. [_snapMaxSideMeters]).
  List<List<LatLng>> get snapNeighbours => [
        for (final e in _knownPlantations.entries)
          if ((_knownSide[e.key] ?? double.infinity) <= _snapMaxSideMeters)
            [
              for (final c in e.value.coordinates)
                LatLng(c.latitude, c.longitude)
            ],
      ];

  /// Карточка соседа и проверка наложения работают с FormeMapPlantation.
  static FormeMapPlantation _fromNearby(NearbyPlantation p) =>
      FormeMapPlantation(
        id: p.id,
        coordinates: [
          for (final (lat, lng) in p.coordinates)
            FormeMapCoordinate(latitude: lat, longitude: lng),
        ],
        isChecked: p.status == NearbyStatus.approved,
        isRejected: p.status == NearbyStatus.rejected,
        totalArea: p.chegaraArea,
        farmerName: p.farmerName,
        konturNumber: const [],
      );

  void _updateUserPlantationsPolygons() {
    nearbyPolygons.clear();
    // Remove existing tooltip markers for plantations
    markers.removeWhere(
      (marker) => marker.markerId.value.startsWith('plantation_info_'),
    );
    debugPrint(
        'Updating user plantations polygons for ${userPlantations.length} plantations');

    for (final plantation in userPlantations) {
      if (plantation.coordinates.isNotEmpty) {
        final coordinates = plantation.coordinates
            .map((coord) => LatLng(coord.latitude, coord.longitude))
            .toList();

        // Проверяем, что полигон замкнут
        if (coordinates.length >= 3) {
          // Если полигон не замкнут, замыкаем его
          if (coordinates.first.latitude != coordinates.last.latitude ||
              coordinates.first.longitude != coordinates.last.longitude) {
            coordinates.add(coordinates.first);
          }

          // Те же цвета, что в plantation_map_view_vm и в легендах.
          final color = MapColors.of(plantation.status.$2);

          // Добавляем полигон
          nearbyPolygons.add(
            Polygon(
              polygonId: PolygonId('user_plantation_${plantation.id}'),
              points: coordinates,
              fillColor: color.withValues(alpha: 0.3),
              strokeColor: color,
              strokeWidth: 3,
              consumeTapEvents: true,
              onTap: () =>
                  onPolygonTap(PolygonId('user_plantation_${plantation.id}')),
            ),
          );

          _addPlantationTooltipMarker(
            plantation: plantation,
            coordinates: coordinates,
          );
        }
      }
    }

    // Уведомляем UI об обновлении
    _safeNotifyListeners();
  }

  void _addPlantationTooltipMarker({
    required FormeMapPlantation plantation,
    required List<LatLng> coordinates,
  }) {
    if (coordinates.isEmpty) return;

    final centroid = _calculatePolygonCentroid(coordinates);
    final markerId = MarkerId('plantation_info_${plantation.id}');
    final (statusLabel, status) = plantation.status;
    final markerColor = switch (status) {
      AppStatus.approved => BitmapDescriptor.hueGreen,
      AppStatus.rejected => BitmapDescriptor.hueRed,
      _ => BitmapDescriptor.hueOrange,
    };

    markers.add(
      Marker(
        markerId: markerId,
        position: centroid,
        icon: BitmapDescriptor.defaultMarkerWithHue(markerColor),
        // Подключаем к нативному ClusterManager — при большом числе
        // плантаций (десятки-сотни в одном районе) маркеры автоматически
        // группируются в кластеры на низком zoom вместо захламления
        // экрана десятками наложенных друг на друга пинов.
        clusterManagerId: const ClusterManagerId(_plantationClusterId),
        infoWindow: InfoWindow(
          title: plantation.farmerName ??
              AppStrings.plantationTitle(plantation.id),
          snippet: [
            AppStrings.plantationNo(plantation.id),
            if (plantation.totalArea != null)
              formatHectares(plantation.totalArea!),
            statusLabel,
          ].join(' • '),
          onTap: () => _handlePlantationInfoTap(plantation),
        ),
        onTap: () {
          // Также показываем всплывающее окно при прямом тапе по маркеру
          selectedPlantation = plantation;
          showPlantationDialog = true;
          _safeNotifyListeners();
        },
      ),
    );
  }

  LatLng _calculatePolygonCentroid(List<LatLng> points) {
    if (points.isEmpty) {
      return centerPoint ?? uzbLatLng;
    }

    double latitudeSum = 0;
    double longitudeSum = 0;

    final uniquePoints = List<LatLng>.from(points);
    if (uniquePoints.length > 1 &&
        uniquePoints.first.latitude == uniquePoints.last.latitude &&
        uniquePoints.first.longitude == uniquePoints.last.longitude) {
      uniquePoints.removeLast();
    }

    for (final point in uniquePoints) {
      latitudeSum += point.latitude;
      longitudeSum += point.longitude;
    }

    return LatLng(
      latitudeSum / uniquePoints.length,
      longitudeSum / uniquePoints.length,
    );
  }

  void _handlePlantationInfoTap(FormeMapPlantation plantation) {
    selectedPlantation = plantation;
    showPlantationDialog = true;
    _safeNotifyListeners();
  }

  void onPolygonTap(PolygonId polygonId) {
    debugPrint('Polygon tapped: ${polygonId.value}');

    // Найти плантацию по ID полигона
    final plantationId = polygonId.value.replaceFirst('user_plantation_', '');
    final plantationIndex = userPlantations.indexWhere(
      (p) => p.id.toString() == plantationId,
    );

    if (plantationIndex == -1) {
      debugPrint('Plantation not found for polygon: ${polygonId.value}');
      return;
    }

    final plantation = userPlantations[plantationIndex];

    debugPrint('Selected plantation: ${plantation.id}');

    // Устанавливаем выбранную плантацию и показываем диалог
    selectedPlantation = plantation;
    showPlantationDialog = true;
    final markerId = MarkerId('plantation_info_${plantation.id}');
    if (mapController != null) {
      // Маркер внутри кластера без MarkerController — нативный «Invalid markerId».
      mapController!.showMarkerInfoWindow(markerId).catchError((_) {});
    }
    _safeNotifyListeners();
  }

  void closePlantationDialog() {
    if (selectedPlantation != null && mapController != null) {
      mapController!
          .hideMarkerInfoWindow(
            MarkerId('plantation_info_${selectedPlantation!.id}'),
          )
          .catchError((_) {});
    }
    selectedPlantation = null;
    showPlantationDialog = false;
    _safeNotifyListeners();
  }

  void onTap(LatLng position) {
    // Проверяем, был ли клик по полигону
    bool tappedOnPolygon = false;
    for (final polygon in nearbyPolygons) {
      if (_isPointInPolygon(position, polygon.points)) {
        debugPrint('Tap detected inside polygon: ${polygon.polygonId.value}');
        onPolygonTap(polygon.polygonId);
        tappedOnPolygon = true;
        break;
      }
    }

    // Если клик не по полигону, обрабатываем как обычный клик по карте
    if (!tappedOnPolygon) {
      // Тап мимо закрывает карточку плантации.
      if (showPlantationDialog) closePlantationDialog();
      // При тапе обновляем элементы рисования для обновления предварительной линии
      _updateDrawingElements();
    }

    _safeNotifyListeners();
  }

  // Проверяет, находится ли точка внутри полигона
  bool _isPointInPolygon(LatLng point, List<LatLng> polygon) =>
      GeoUtils.isPointInPolygon(
        point.latitude,
        point.longitude,
        polygon.map((p) => (p.latitude, p.longitude)).toList(),
      );

  // Порог прилипания к границе соседнего полигона, в метрах — точнее,
  // чем closing-hint (это точная привязка границы, не просто визуальный
  // сигнал), чтобы не срабатывать случайно на любой точке рядом с чужим
  // участком.
  static const double _snapToEdgeThresholdMeters = 3.0;

  // Ближе — та же точка: второй тап «+» без движения карты.
  static const double _minPointSpacingMeters = 0.5;

  /// Ставит точку под прицелом. false — точка не встала.
  Future<bool> addPointAtRulerPosition() async {
    if (mapController == null || !canAddPoint) return false;

    // Получаем центр карты
    final LatLngBounds center;
    try {
      center = await mapController!.getVisibleRegion();
    } catch (e) {
      debugPrint('Error getting map center: $e');
      return false;
    }
    if (_isDisposed) return false;
    final centerLat =
        (center.northeast.latitude + center.southwest.latitude) / 2;
    final centerLng =
        (center.northeast.longitude + center.southwest.longitude) / 2;
    LatLng centerPosition = LatLng(centerLat, centerLng);

    // Snap-to-edge: если крестик рядом с границей уже существующего
    // соседнего участка — прилипаем к ней, чтобы не оставлять узкую
    // полоску незанятой земли между двумя смежными плантациями из-за
    // ручной неточности постановки точки.
    final sub = subArea;
    if (sub != null) {
      // Участок: к углам и линиям контура и соседних участков — смежные
      // зоны встают вплотную, без наложения и щелей (map_geometry).
      centerPosition = snapSubAreaPoint(centerPosition,
          contour: sub.contour, others: sub.exclusiveOthers);
    }
    var bestSnapDistance = double.infinity;
    (double, double)? bestSnapPoint;
    for (final polygon
        in sub == null ? snapNeighbours : const <List<LatLng>>[]) {
      final polygonCoords =
          polygon.map((p) => (p.latitude, p.longitude)).toList();
      final (snapPoint, distance) = GeoUtils.nearestPointOnPolygonEdge(
        centerPosition.latitude,
        centerPosition.longitude,
        polygonCoords,
      );
      if (distance < bestSnapDistance) {
        bestSnapDistance = distance;
        bestSnapPoint = snapPoint;
      }
    }
    if (bestSnapPoint != null &&
        bestSnapDistance <= _snapToEdgeThresholdMeters) {
      final (snapLat, snapLng) = bestSnapPoint;
      centerPosition = LatLng(snapLat, snapLng);
    }

    if (drawingPoints.isNotEmpty &&
        calculateDistance(drawingPoints.last, centerPosition) <
            _minPointSpacingMeters) {
      return false;
    }

    // Тактильное подтверждение — единственный визуальный отклик на тап
    // "+" это крохотная точка где-то на карте, легко не заметить сам
    // факт, что точка встала.
    HapticFeedback.lightImpact();

    // Добавляем точку в центре карты
    drawingPoints.add(centerPosition);

    // Рассчитываем расстояние до предыдущей точки
    if (drawingPoints.length > 1) {
      final distance = calculateDistance(
          drawingPoints[drawingPoints.length - 2],
          drawingPoints[drawingPoints.length - 1]);
      segmentDistances.add(distance);
    }

    _updateDrawingElements();
    _safeNotifyListeners();
    return true;
  }

  /// Центр карты под прицелом — из onCameraMove, без async getVisibleRegion:
  /// контур пересобирается синхронно, и notify вызывающего его уже видит.
  LatLng? _cameraTarget;

  void _updateDrawingElements() {
    // Очищаем все элементы рисования
    polylines.clear();
    polygons.clear();

    // Всегда обновляем маркеры, даже если точек нет
    _updatePolygonMarkers();

    // Если есть точки, рисуем линии и полигон
    if (drawingPoints.isNotEmpty) {
      // Пока рисуем — открытая цепочка 1→…→N без замыкающего ребра N→1:
      // обводка полигона рисовала его, и от первой точки всегда шёл
      // «луч». Полигон даёт только заливку площади.
      if (drawingPoints.length >= 3) {
        polygons.add(
          Polygon(
            polygonId: const PolygonId('drawing_polygon'),
            points: List<LatLng>.from(drawingPoints),
            fillColor: MapColors.drawing.withValues(alpha: 0.25),
            strokeWidth: 0,
            zIndex: 2,
          ),
        );
      }
      if (drawingPoints.length >= 2) {
        _addDrawingLine('drawing_polyline_chain', drawingPoints);
      }

      _updateAimLine();
    }
  }

  /// Линия-прицел от последней точки до центра карты — куда встанет
  /// следующая. Идёт за картой из [onClusterCameraMove].
  void _updateAimLine() {
    polylines.removeWhere((p) => p.polylineId.value.startsWith('drawing_aim'));
    final target = _cameraTarget;
    if (drawingPoints.isEmpty || target == null) return;
    _addDrawingLine('drawing_aim', [drawingPoints.last, target]);
  }

  /// Яркая линия 4 dp на тёмном подслое 8 dp: читается на любом снимке.
  void _addDrawingLine(String id, List<LatLng> points) {
    polylines.add(Polyline(
      polylineId: PolylineId('${id}_underlay'),
      points: List<LatLng>.from(points),
      color: MapColors.underlay,
      width: 8,
      zIndex: 1,
    ));
    polylines.add(Polyline(
      polylineId: PolylineId(id),
      points: List<LatLng>.from(points),
      color: MapColors.drawing,
      width: 4,
      zIndex: 2,
    ));
  }

  // Новый метод для обновления маркеров точек полигона с поддержкой drag
  void _updatePolygonMarkers() {
    debugPrint(
        '_updatePolygonMarkers called: drawingPoints.length = ${drawingPoints.length}');

    // Удаляем только маркеры точек рисования пользователя, оставляем маркер локации
    markers.removeWhere((marker) =>
        marker.markerId.value.startsWith('drawing_point_') ||
        marker.markerId.value == 'current_location' ||
        marker.markerId.value == 'ruler_marker');

    // Восстанавливаем маркер текущей локации если есть
    if (userArrowIcon != null && currentLocation != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('current_location'),
          position: currentLocation!,
          icon: userArrowIcon!,
          rotation: userHeading,
          anchor: const Offset(0.5, 0.5),
          infoWindow: const InfoWindow(title: 'Siz şu yerdasiz'),
        ),
      );
      debugPrint('Added current location marker');
    }

    // Центральная точка больше не нужна, так как есть линейка в центре экрана

    // Добавляем маркеры для каждой точки рисования — кастомная
    // номерованная иконка (createPolygonVertexIcon) вместо родовой жёлтой
    // Google-капли, согласована по цвету с info-синей линией/полигоном
    // рисования. Пока номер ещё не в кэше — временный fallback-маркер,
    // подменяется на кастомный асинхронно без блокировки текущего кадра.
    for (int i = 0; i < drawingPoints.length; i++) {
      final point = drawingPoints[i];
      final number = i + 1;
      final cachedIcon = _vertexIconCache[number];

      markers.add(
        Marker(
          markerId: MarkerId('drawing_point_$i'),
          position: point,
          icon: cachedIcon ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          anchor: const Offset(0.5, 0.5),
          draggable: true,
          onDragEnd: (newPosition) => moveDrawingPoint(i, newPosition),
          infoWindow: InfoWindow(
            title: 'Nuqta $number',
            snippet: i > 0 ? formatMeters(segmentDistances[i - 1]) : null,
          ),
        ),
      );

      if (cachedIcon == null) {
        _loadVertexIcon(number);
      }
    }

    debugPrint('Total markers: ${markers.length}');
  }

  final Set<int> _pendingVertexIcons = {};

  Future<void> _loadVertexIcon(int number) async {
    if (_vertexIconCache.containsKey(number) ||
        _pendingVertexIcons.contains(number)) {
      return;
    }
    _pendingVertexIcons.add(number);
    try {
      _vertexIconCache[number] =
          await MarkerIconUtils.createPolygonVertexIcon(number);
      _updatePolygonMarkers();
      _safeNotifyListeners();
    } catch (e) {
      debugPrint('Failed to load polygon vertex icon $number: $e');
    } finally {
      _pendingVertexIcons.remove(number);
    }
  }

  /// Перетащили вершину. Участок прилипает так же, как точка с «+».
  void moveDrawingPoint(int index, LatLng newPosition) {
    if (index < 0 || index >= drawingPoints.length) return;
    final sub = subArea;
    drawingPoints[index] = sub == null
        ? newPosition
        : snapSubAreaPoint(newPosition,
            contour: sub.contour, others: sub.exclusiveOthers);

    // Пересчитываем расстояния
    if (index > 0) {
      segmentDistances[index - 1] =
          calculateDistance(drawingPoints[index - 1], drawingPoints[index]);
    }
    if (index < drawingPoints.length - 1) {
      segmentDistances[index] =
          calculateDistance(drawingPoints[index], drawingPoints[index + 1]);
    }

    _updateDrawingElements();
    _safeNotifyListeners();
  }

  void removeLastPoint() {
    if (drawingPoints.isNotEmpty) {
      HapticFeedback.selectionClick();
      drawingPoints.removeLast();
      if (segmentDistances.isNotEmpty) {
        segmentDistances.removeLast();
      }
      _updateDrawingElements();
      _safeNotifyListeners();
    }
  }

  double getPolygonArea() {
    if (drawingPoints.length < 3) return 0.0;
    // Конвертируем из квадратных метров в гектары (1 га = 10,000 м²)
    return calculatePolygonArea(drawingPoints) / 10000.0;
  }

  Future<void> requestLocationPermission() async {
    try {
      await _requestLocationPermission();
    } catch (e) {
      // Например, второй requestPermission, пока первый диалог открыт.
      debugPrint('Location permission check failed: $e');
      isLocationPermissionGranted = false;
      locationProblem = LocationProblem.denied;
      _safeNotifyListeners();
    }
  }

  Future<void> _requestLocationPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      // Экран покажет плашку «Yoqish» — сами настройки не открываем.
      isLocationPermissionGranted = false;
      locationProblem = LocationProblem.serviceDisabled;
      _safeNotifyListeners();
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    // deniedForever системный диалог уже не покажет — ведём в настройки.
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    isLocationPermissionGranted = permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
    locationProblem = switch (permission) {
      LocationPermission.denied => LocationProblem.denied,
      LocationPermission.deniedForever => LocationProblem.deniedForever,
      _ => null,
    };

    _safeNotifyListeners();
  }

  /// Кнопка плашки: включить службу, открыть настройки или спросить снова.
  Future<void> fixLocationProblem() async {
    // Зовётся из onPressed без await — ошибка ушла бы в зону.
    try {
      switch (locationProblem) {
        case LocationProblem.serviceDisabled:
          await Geolocator.openLocationSettings();
        case LocationProblem.deniedForever:
          await Geolocator.openAppSettings();
        case LocationProblem.denied:
          await recheckLocation();
        case null:
          break;
      }
    } catch (e) {
      debugPrint('fixLocationProblem failed: $e');
    }
  }

  /// Повторная попытка после возврата в приложение (настройки, диалог).
  Future<void> recheckLocation() async {
    if (_locating) return;
    isLocationPermissionGranted = false;
    await getCurrentLocation();
  }

  List<Coordinate> cordinatesConverter() {
    List<Coordinate> coordinates = drawingPoints.map((point) {
      return Coordinate(
        latitude: point.latitude,
        longitude: point.longitude,
      );
    }).toList();

    return coordinates;
  }

  /// Наложение на соседа; касание и общая граница — не наложение.
  bool doPolygonsIntersect(List<LatLng> polygon1, List<LatLng> polygon2) =>
      polygonsOverlap(polygon1, polygon2);

  /// Контур «бантиком» — площадь по Гауссу для него неверна.
  bool hasSelfIntersection() => isSelfIntersecting(drawingPoints);

  // Проверка пересечения нового полигона с существующими плантациями
  bool checkPolygonOverlap() {
    if (drawingPoints.length < 3) {
      return false;
    }

    // Проверяем пересечение с каждой существующей плантацией
    for (final plantation in userPlantations) {
      if (plantation.coordinates.isEmpty || plantation.coordinates.length < 3) {
        continue;
      }

      // Конвертируем координаты плантации в LatLng
      List<LatLng> plantationCoords = plantation.coordinates
          .map((coord) => LatLng(coord.latitude, coord.longitude))
          .toList();

      // Проверяем пересечение
      if (doPolygonsIntersect(drawingPoints, plantationCoords)) {
        debugPrint('Overlap detected with plantation ${plantation.id}');
        return true;
      }
    }

    return false;
  }

  /// Проверки контура перед «Keyingi» / «Tayyor»: расстояние, самопересечение,
  /// свежие соседи вокруг и наложение на них. null — можно дальше.
  Future<String?> validateContour() async {
    if (drawingPoints.length < 3) return "Kamida 3 ta nuqta qöying";
    final limitError =
        validateCoordinatesWithLimit(drawingPoints, currentLocation);
    if (limitError != null) return limitError;
    if (hasSelfIntersection()) return "Çegara öz-özini kesib ötmoqda";
    // Без проверки соседей контур не пропускаем: нарисовать поверх чужой
    // плантации нельзя ни онлайн, ни офлайн.
    if (!await loadNearbyAroundDrawing()) {
      return "Qöşni plantatsiyalar yuklanmadi, kesişiş tekşirilmadi. "
          "Internetni tekşirib, qayta urinib köring";
    }
    if (checkPolygonOverlap()) {
      return "Plantatsiya boşqa plantatsiyalar ustiga çizilgan. "
          "Iltimos, boşqa joy tanlang";
    }
    return null;
  }

  /// Загрузить лимит координат из storage
  Future<void> loadLimitKm() async {
    final storedLimitKm = await AppStorage.$readDouble(key: StorageKey.limitKm);
    _limitKm = storedLimitKm ?? 1.0; // Дефолт 1 км если не установлен
    debugPrint('📍 Loaded coordinate limit: $_limitKm km');
  }

  /// Валидировать координаты с учетом лимита
  /// Возвращает null если валидно, иначе сообщение об ошибке
  String? validateCoordinatesWithLimit(
      List<LatLng> coordinates, LatLng? currentLocation) {
    // Разрешение могли отозвать или выключить GPS уже после фикса —
    // старая точка тогда не доказывает, что юзер на месте.
    if (!isLocationPermissionGranted || locationProblem != null) {
      return "Joylaşuvga ruxsat bering va GPS-ni yoqing";
    }
    if (currentLocation == null) {
      return "Foydalanuvçi joylaşuvi aniqlanmadi";
    }

    if (isMockedLocation) {
      return "Joylaşuv soxta. Soxta GPS ilovalarini öçirib, qayta urinib köring";
    }

    if (coordinates.length < 3) {
      return "Kamida 3 ta nuqta qöying";
    }

    // Проверяем, находится ли пользователь внутри полигона
    final isInside = _isPointInPolygon(currentLocation, coordinates);

    // Если не внутри, проверяем минимальное расстояние
    if (!isInside) {
      final minDistance = findMinimumDistance(coordinates, currentLocation);
      final limitMeters = _limitKm * 1000; // Конвертируем км в метры

      if (minDistance > limitMeters) {
        return "Siz çizilgan maydondan ${formatKm(_limitKm)} dan uzoqdasiz. "
            "Maydonga yaqinroq borib, qayta urinib köring";
      }
    }

    return null; // Валидно
  }

  bool _locating = false;

  Future<void> getCurrentLocation() async {
    if (_locating) return;
    _locating = true;
    try {
      await _getCurrentLocation();
    } catch (e) {
      // Вызывается без await (postFrame, resume) — не роняем в зону.
      debugPrint('getCurrentLocation failed: $e');
    } finally {
      _locating = false;
    }
  }

  Future<void> _getCurrentLocation() async {
    if (!isLocationPermissionGranted) {
      await requestLocationPermission();
    }

    // Загружаем лимит координат при инициализации
    await loadLimitKm();

    _setLoading(true);
    locationTimedOut = false;
    try {
      if (isLocationPermissionGranted) {
        // Без лимита в помещении вызов висит вечно, и повтор невозможен.
        final position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.high, timeLimit: _locationTimeout));
        isMockedLocation = position.isMocked;
        currentLocation = LatLng(position.latitude, position.longitude);
        centerPoint = currentLocation; // Обновляем центральную точку
        // Поток мог упасть, пока не было разрешения, — поднимаем заново.
        if (mapController != null && !isPositionStreamActive) {
          startUserHeadingUpdates();
        }
      }
      // Без разрешения currentLocation остаётся null: подставной Ташкент
      // прошёл бы проверку расстояния вместо реального GPS.

      // Загружаем иконку пользователя
      await loadUserArrowIcon();

      // Добавляем маркер текущего местоположения только если иконка загружена
      if (userArrowIcon != null && currentLocation != null) {
        markers.removeWhere(
            (marker) => marker.markerId.value == 'current_location');
        markers.add(
          Marker(
            markerId: const MarkerId('current_location'),
            position: currentLocation!,
            icon: userArrowIcon!,
            rotation: userHeading,
            anchor: const Offset(0.5, 0.5),
            infoWindow: const InfoWindow(title: 'Siz şu yerdasiz'),
          ),
        );
      }

      // Пока ждали GPS, экран могли закрыть — контроллер уже мёртв.
      // При правке контура камера остаётся на плантации.
      if (!_isDisposed &&
          mapController != null &&
          currentLocation != null &&
          contourInitial == null) {
        mapController!
            .animateCamera(CameraUpdate.newCameraPosition(
              CameraPosition(target: currentLocation!, zoom: 18),
            ))
            .catchError((_) {});
      }
    } on TimeoutException {
      locationTimedOut = true;
    } catch (e) {
      // Последний реальный фикс (если был) оставляем, подставной не ставим.
      debugPrint('Error getting location: $e');
    } finally {
      _setLoading(false);
      _safeNotifyListeners();
    }
  }

  // ============= CLUSTERING (native google_maps_flutter ClusterManager) =============

  DateTime _lastAimNotify = DateTime(0);

  void onClusterCameraMove(CameraPosition position) {
    _cameraTarget = position.target;
    // Линия-прицел: notify не чаще ~15 раз в секунду — каждый notify
    // пересобирает экран и сравнивает все полигоны и маркеры карты.
    // Последнее положение дорисует [onCameraIdle].
    if (drawingPoints.isNotEmpty) {
      _updateAimLine();
      final now = DateTime.now();
      if (now.difference(_lastAimNotify) >= const Duration(milliseconds: 66)) {
        _lastAimNotify = now;
        _safeNotifyListeners();
      }
    }
    if (position.zoom == _currentZoom) return;
    final wasVisible = arePolygonsVisible;
    _currentZoom = position.zoom;
    if (wasVisible != arePolygonsVisible) {
      _safeNotifyListeners();
    }
  }

  Timer? _nearbyDebounce;

  void onCameraIdle() {
    if (drawingPoints.isNotEmpty) _safeNotifyListeners();
    // Лимит бэка 60 запросов в минуту — грузим после остановки карты.
    _nearbyDebounce?.cancel();
    _nearbyDebounce =
        Timer(const Duration(milliseconds: 300), loadNearbyPlantations);
  }

  Future<void> onClusterTap(Cluster cluster) async {
    if (mapController == null) return;
    final targetZoom = (_currentZoom + 2).clamp(10.0, 18.0);
    await mapController!.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: cluster.position, zoom: targetZoom),
      ),
    );
  }
}
