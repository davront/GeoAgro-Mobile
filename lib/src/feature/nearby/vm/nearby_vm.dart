import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../localization/app_strings.dart';
import '../../../core/server/api/api_constants.dart';
import '../../../core/services/district_boundary_service.dart';
import '../../../core/setting/setup.dart' show districtId, fruitList;
import '../../../core/utils/dio_error_utils.dart';
import '../../../data/model/fruits/fruit_model.dart';
import '../../../data/model/plantation/nearby_plantation_model.dart';
import '../../../data/repository/app_repository_impl.dart';

/// «Yaqin plantatsiyalar» (GA-33): все плантации вокруг для любой роли.
/// Карта и список делят поиск и фильтры; карта грузит видимую область,
/// список — страницы, ближайшие первыми.
class NearbyVm extends ChangeNotifier {
  final AppRepositoryImpl _repo;

  NearbyVm(this._repo);

  /// Без GPS — центр Узбекистана; на этом зуме область больше лимита,
  /// поэтому карта сразу просит приблизить, а не шлёт запрос впустую.
  static const LatLng fallbackCenter = LatLng(41.3, 64.5);
  static const double fallbackZoom = 6;
  static const double myLocationZoom = 15;
  static const double polygonZoom = 13;

  NearbyFilter filter = const NearbyFilter();
  bool showMap = true;

  LatLng? myLocation;
  bool locationUnavailable = false;

  // ===== Карта =====
  GoogleMapController? mapController;

  /// Границы области/районов пользователя — как на экране рисования.
  final Set<Polygon> regionBoundaries = {};

  /// Где была камера: карта пересоздаётся после режима рисования и
  /// должна открыться там же, а не снова на GPS.
  CameraPosition? lastCamera;
  double _zoom = fallbackZoom;
  List<NearbyPlantation> mapPlantations = [];
  bool mapTooMany = false;
  bool mapNeedsZoom = false;
  bool isMapLoading = false;
  String? mapError;
  Timer? _debounce;
  int _mapRequestId = 0;

  NearbyPlantation? selected;

  /// Кнопка «Batafsil»: своя плантация — сразу, чужая — только если
  /// полная карточка реально отдаётся этому пользователю.
  bool canOpenSelected = false;

  bool get showPolygons => _zoom >= polygonZoom && !mapTooMany;

  // ===== Список =====
  final List<NearbyPlantation> items = [];
  bool isLoading = false;
  bool isFetchingMore = false;
  bool canLoadNext = false;
  String? errorMessage;
  int _page = 1;
  bool _listLoaded = false;

  /// Одна точка на всю сессию списка: свежий GPS на каждой странице сдвигает
  /// порядок и даёт дубли. Обновляется только pull-to-refresh.
  LatLng? _listPoint;

  bool get listSortedByDistance => _listPoint != null;

  // ===== Справочники фильтров =====
  List<DistrictOption> districts = [];
  List<FruitModel> fruits = [];

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> init() async {
    unawaited(_loadBoundaries());
    await _locate(moveCamera: true);
  }

  Future<void> _loadBoundaries() async {
    final boundaries = await DistrictBoundaryService.loadForCurrentUser();
    if (boundaries.isEmpty) return;
    regionBoundaries
      ..clear()
      ..addAll(boundaries);
    _notify();
  }

  /// Сначала последняя известная точка — камера встаёт сразу; свежая
  /// точка в помещении может не прийти и за 10 с. Камеру двигаем только
  /// на первой найденной точке, чтобы не дёргать карту под пальцем.
  Future<void> _locate({bool moveCamera = false}) async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        locationUnavailable = true;
        _notify();
        return;
      }
    } catch (e) {
      debugPrint('NearbyVm: location permission error: $e');
      locationUnavailable = myLocation == null;
      _notify();
      return;
    }

    void found(Position pos) {
      final first = myLocation == null;
      myLocation = LatLng(pos.latitude, pos.longitude);
      locationUnavailable = false;
      _notify();
      if (moveCamera && first) _moveToMyLocation();
    }

    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) found(last);
    } catch (e) {
      debugPrint('NearbyVm: last known location error: $e');
    }

    try {
      found(await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      ));
    } catch (e) {
      debugPrint('NearbyVm: location unavailable: $e');
      locationUnavailable = myLocation == null;
      _notify();
    }
  }

  void _moveToMyLocation() {
    final target = myLocation;
    if (target == null) return;
    _animate(CameraUpdate.newLatLngZoom(target, myLocationZoom));
  }

  /// Карту могли убрать (рисование, список), пока шёл GPS или запрос.
  Future<void> _animate(CameraUpdate update) async {
    try {
      await mapController?.animateCamera(update);
    } catch (e) {
      debugPrint('NearbyVm: camera move skipped: $e');
    }
  }

  void onMapCreated(GoogleMapController controller) {
    mapController = controller;
    if (lastCamera == null) _moveToMyLocation();
  }

  /// Карта уходит с экрана (рисование) — старый контроллер мёртв.
  void detachMap() => mapController = null;

  void onCameraMove(CameraPosition position) {
    lastCamera = position;
    final wasPolygons = showPolygons;
    _zoom = position.zoom;
    if (wasPolygons != showPolygons) _notify();
  }

  /// Запрос только после остановки карты: лимит бэка — 60 запросов в минуту.
  void onCameraIdle() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), loadMap);
  }

  Future<void> loadMap() async {
    final controller = mapController;
    if (controller == null || _disposed) return;

    final LatLngBounds bounds;
    try {
      bounds = await controller.getVisibleRegion();
    } catch (_) {
      return; // карта уже уничтожена
    }
    final sw = bounds.southwest;
    final ne = bounds.northeast;
    if (!NearbyBounds.withinLimit(
        sw.latitude, sw.longitude, ne.latitude, ne.longitude)) {
      _mapRequestId++; // ответ на прежнюю область больше не нужен
      mapNeedsZoom = true;
      mapTooMany = false;
      mapError = null;
      isMapLoading = false;
      mapPlantations = [];
      _notify();
      return;
    }

    final requestId = ++_mapRequestId;
    mapNeedsZoom = false;
    isMapLoading = true;
    _notify();

    final me = myLocation;
    try {
      final data = await _repo.getNearbyPlantationsMap({
        ...filter.toParams(myDistrictId: districtId),
        'min_lat': sw.latitude,
        'min_lng': sw.longitude,
        'max_lat': ne.latitude,
        'max_lng': ne.longitude,
        // Для расстояния в карточке выбранной плантации.
        if (me != null) 'lat': me.latitude,
        if (me != null) 'lng': me.longitude,
      });
      if (requestId != _mapRequestId) return;
      if (data == null) {
        mapError =
            AppRepositoryImpl.lastErrorMessage ?? AppStrings.networkError;
      } else {
        final response = NearbyMapResponse.fromJson(jsonDecode(data));
        mapPlantations = response.results;
        mapTooMany = response.tooMany;
        mapError = null;
      }
    } catch (e, stack) {
      if (requestId != _mapRequestId) return;
      debugPrint('NearbyVm.loadMap error: $e\n$stack');
      mapError = DioErrorUtils.messageFromAny(e);
    }
    isMapLoading = false;
    _notify();
  }

  Future<void> loadList({bool isLoadMore = false}) async {
    if (isLoadMore && (!canLoadNext || isFetchingMore || isLoading)) return;

    if (isLoadMore) {
      isFetchingMore = true;
    } else {
      _listPoint ??= myLocation;
      _page = 1;
      isLoading = true;
      errorMessage = null;
    }
    _listLoaded = true;
    _notify();

    final point = _listPoint;
    try {
      final data = await _repo.getNearbyPlantations({
        ...filter.toParams(myDistrictId: districtId),
        'page': _page,
        'page_size': ApiParams.pageSize,
        if (point != null) 'lat': point.latitude,
        if (point != null) 'lng': point.longitude,
      });
      if (data == null) {
        errorMessage =
            AppRepositoryImpl.lastErrorMessage ?? AppStrings.networkError;
      } else {
        final response = NearbyListResponse.fromJson(jsonDecode(data));
        if (!isLoadMore) items.clear();
        items.addAll(response.results);
        canLoadNext = response.hasNext;
        _page++;
      }
    } catch (e, stack) {
      debugPrint('NearbyVm.loadList error: $e\n$stack');
      errorMessage = DioErrorUtils.messageFromAny(e);
    } finally {
      isLoading = false;
      isFetchingMore = false;
      _notify();
    }
  }

  /// Pull-to-refresh: новая точка GPS и список с первой страницы.
  Future<void> refreshList() async {
    await _locate();
    _listPoint = myLocation;
    await loadList();
  }

  void setShowMap(bool value) {
    if (showMap == value) return;
    showMap = value;
    _notify();
    if (!value && !_listLoaded) loadList();
  }

  void setSearch(String query) {
    final trimmed = query.trim();
    applyFilter(
        filter.copyWith(search: () => trimmed.isEmpty ? null : trimmed));
  }

  void applyFilter(NearbyFilter value) {
    filter = value;
    clearSelection();
    loadMap();
    if (_listLoaded) loadList();
  }

  /// Из списка: показать плантацию на карте и сразу открыть её карточку.
  void showOnMap(NearbyPlantation plantation) {
    showMap = true;
    select(plantation);
    if (plantation.hasCenter) {
      _animate(CameraUpdate.newLatLngZoom(
        LatLng(plantation.centerLat!, plantation.centerLng!),
        16,
      ));
    }
  }

  Future<void> select(NearbyPlantation plantation) async {
    selected = plantation;
    canOpenSelected = plantation.isMine;
    _notify();
    if (plantation.isMine) return;

    // ApiService.get возвращает null на 403/404 — значит, карточка недоступна.
    final detail = await _repo.getPlantationDetail(id: plantation.id);
    if (selected?.id != plantation.id) return;
    canOpenSelected = detail != null;
    _notify();
  }

  void clearSelection() {
    if (selected == null) return;
    selected = null;
    canOpenSelected = false;
    _notify();
  }

  /// Справочники для фильтров — один раз, при первом открытии панели.
  Future<void> loadDictionaries() async {
    if (districts.isEmpty) {
      try {
        final data = await _repo.getDistricts();
        if (data != null) districts = DistrictOption.listFrom(jsonDecode(data));
      } catch (e) {
        debugPrint('NearbyVm.loadDistricts error: $e');
      }
    }
    if (fruits.isEmpty) {
      if (fruitList.isNotEmpty) {
        fruits = fruitList;
      } else {
        try {
          final data = await _repo.getFruits();
          if (data != null) fruits = fruitModelFromJson(data);
        } catch (e) {
          // getFruits на ошибке отдаёт текст, а не JSON — фильтр без фруктов.
          debugPrint('NearbyVm.loadFruits error: $e');
        }
      }
    }
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    super.dispose();
  }
}
