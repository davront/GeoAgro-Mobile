import '../../../core/utils/geo_utils.dart';

/// Плантация из GA-33: `GET /api/plantations/nearby/` (список) и
/// `/nearby/map/` (карта). Контур есть только в ответе карты и только
/// когда `too_many == false`.
class NearbyPlantation {
  final int id;
  final String? farmerName;
  final int? districtId;
  final String? districtName;
  final double chegaraArea;
  final String status;
  final List<String> fruits;
  final double? centerLat;
  final double? centerLng;

  /// Метры до центра; 0 — пользователь внутри контура; null — точка не
  /// передана или у плантации нет центра.
  final double? distance;
  final bool isMine;

  /// Контур карты `[[lat, lng], ...]`, упрощённый — только для рисования.
  final List<(double, double)> coordinates;

  const NearbyPlantation({
    required this.id,
    required this.status,
    this.farmerName,
    this.districtId,
    this.districtName,
    this.chegaraArea = 0,
    this.fruits = const [],
    this.centerLat,
    this.centerLng,
    this.distance,
    this.isMine = false,
    this.coordinates = const [],
  });

  bool get hasCenter => centerLat != null && centerLng != null;

  factory NearbyPlantation.fromJson(Map<String, dynamic> json) {
    final district = json['district'];
    return NearbyPlantation(
      id: _asInt(json['id']) ?? 0,
      farmerName: json['farmer_name']?.toString(),
      districtId: district is Map ? _asInt(district['id']) : null,
      districtName: district is Map ? district['name']?.toString() : null,
      chegaraArea: _asDouble(json['chegara_area']) ?? 0,
      status: json['status']?.toString() ?? NearbyStatus.pending,
      fruits: json['fruits'] is List
          ? (json['fruits'] as List).map((e) => e.toString()).toList()
          : const [],
      centerLat: _asDouble(json['center_lat']),
      centerLng: _asDouble(json['center_lng']),
      distance: _asDouble(json['distance']),
      isMine: json['is_mine'] == true,
      coordinates: _pointsFrom(json['coordinates']),
    );
  }

  static List<(double, double)> _pointsFrom(dynamic raw) {
    if (raw is! List) return const [];
    final points = <(double, double)>[];
    for (final p in raw) {
      if (p is List && p.length >= 2) {
        final lat = _asDouble(p[0]);
        final lng = _asDouble(p[1]);
        if (lat != null && lng != null) points.add((lat, lng));
      }
    }
    return points;
  }
}

/// Значения `status`, которые принимает и отдаёт nearby-API.
/// «На перепроверке» у бэка нет.
class NearbyStatus {
  const NearbyStatus._();

  static const String pending = 'pending';
  static const String approved = 'approved';
  static const String rejected = 'rejected';

  static const List<String> values = [pending, approved, rejected];
}

class NearbyListResponse {
  final int count;
  final String? next;
  final List<NearbyPlantation> results;

  const NearbyListResponse({
    required this.count,
    required this.results,
    this.next,
  });

  bool get hasNext => next != null && next!.isNotEmpty;

  factory NearbyListResponse.fromJson(Map<String, dynamic> json) {
    final results = _plantationsFrom(json['results']);
    return NearbyListResponse(
      count: _asInt(json['count']) ?? results.length,
      next: json['next']?.toString(),
      results: results,
    );
  }
}

class NearbyMapResponse {
  /// В области больше 500 плантаций: пришли первые 500 без контуров.
  final bool tooMany;
  final List<NearbyPlantation> results;

  const NearbyMapResponse({required this.tooMany, required this.results});

  factory NearbyMapResponse.fromJson(Map<String, dynamic> json) =>
      NearbyMapResponse(
        tooMany: json['too_many'] == true,
        results: _plantationsFrom(json['results']),
      );
}

/// Район из `GET /api/common/districts/`; области берутся из него же.
class DistrictOption {
  final int id;
  final String name;
  final int regionId;
  final String regionName;

  const DistrictOption({
    required this.id,
    required this.name,
    required this.regionId,
    required this.regionName,
  });

  static List<DistrictOption> listFrom(dynamic decoded) {
    final raw = decoded is Map ? decoded['results'] : decoded;
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => DistrictOption(
              id: _asInt(e['id']) ?? 0,
              name: e['name']?.toString() ?? '',
              regionId: _asInt(e['region']) ?? 0,
              regionName: e['region_name']?.toString() ?? '',
            ))
        .where((d) => d.id > 0)
        .toList();
  }
}

/// Поиск и фильтры — общие для списка и карты.
class NearbyFilter {
  final String? search;
  final int? regionId;
  final Set<int> districtIds;
  final Set<String> statuses;
  final Set<int> fruitIds;
  final bool mine;

  /// Только район пользователя: перекрывает область и районы из «Hudud».
  final bool myDistrict;

  const NearbyFilter({
    this.search,
    this.regionId,
    this.districtIds = const {},
    this.statuses = const {},
    this.fruitIds = const {},
    this.mine = false,
    this.myDistrict = false,
  });

  /// Поиск не считается: он виден в своём поле, а не чипами.
  bool get hasFilters =>
      regionId != null ||
      districtIds.isNotEmpty ||
      statuses.isNotEmpty ||
      fruitIds.isNotEmpty ||
      mine ||
      myDistrict;

  NearbyFilter copyWith({
    String? Function()? search,
    int? Function()? regionId,
    Set<int>? districtIds,
    Set<String>? statuses,
    Set<int>? fruitIds,
    bool? mine,
    bool? myDistrict,
  }) =>
      NearbyFilter(
        search: search != null ? search() : this.search,
        regionId: regionId != null ? regionId() : this.regionId,
        districtIds: districtIds ?? this.districtIds,
        statuses: statuses ?? this.statuses,
        fruitIds: fruitIds ?? this.fruitIds,
        mine: mine ?? this.mine,
        myDistrict: myDistrict ?? this.myDistrict,
      );

  /// Несколько значений уходят повторяющимся ключом (`status=a&status=b`) —
  /// так Dio кодирует списки по умолчанию, бэк это принимает.
  /// [myDistrictId] — район пользователя; без него [myDistrict] не действует.
  Map<String, dynamic> toParams({int? myDistrictId}) {
    final onlyMyDistrict =
        myDistrict && myDistrictId != null && myDistrictId > 0;
    return {
      if (search != null && search!.trim().isNotEmpty) 'search': search!.trim(),
      if (onlyMyDistrict) 'district_id': [myDistrictId],
      // Районы уточняют область: регион хранится только для панели
      // фильтров, бэку при выбранных районах хватает district_id.
      if (!onlyMyDistrict && regionId != null && districtIds.isEmpty)
        'region_id': regionId,
      if (!onlyMyDistrict && districtIds.isNotEmpty)
        'district_id': districtIds.toList(),
      if (statuses.isNotEmpty) 'status': statuses.toList(),
      if (fruitIds.isNotEmpty) 'fruit': fruitIds.toList(),
      if (mine) 'mine': 'true',
    };
  }
}

class NearbyBounds {
  const NearbyBounds._();

  /// Бэк отвечает 400 на область больше 50 км по стороне; берём с запасом,
  /// чтобы не упираться в его округление.
  static const double maxSideMeters = 49000;

  static bool withinLimit(
      double minLat, double minLng, double maxLat, double maxLng) {
    final midLat = (minLat + maxLat) / 2;
    final width = GeoUtils.haversineMeters(midLat, minLng, midLat, maxLng);
    final height = GeoUtils.haversineMeters(minLat, minLng, maxLat, minLng);
    return width <= maxSideMeters && height <= maxSideMeters;
  }
}

List<NearbyPlantation> _plantationsFrom(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map>()
      .map((e) => NearbyPlantation.fromJson(Map<String, dynamic>.from(e)))
      .toList();
}

int? _asInt(dynamic v) => v is int ? v : int.tryParse(v?.toString() ?? '');

double? _asDouble(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '');
