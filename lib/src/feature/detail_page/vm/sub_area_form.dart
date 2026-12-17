import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../data/model/plantation/new_plantation_model.dart'
    show Coordinate;
import '../../google_map/map_geometry.dart';
import '../../google_map/sub_area_request.dart';

/// Участки внутри плантации (GA-32) в формах создания и правки: полигоны,
/// запрос на рисование, применение и снятие. Порядок: сначала число и
/// проверка суммы, потом рисунок; рисунок заменяет число.
mixin SubAreaForm on ChangeNotifier {
  // ===== Что отдаёт форма =====

  List<Coordinate> get subAreaContour;

  /// Площадь контура с бэка/рисования; null — только по точкам.
  double? get subAreaContourHa;

  TextEditingController subAreaController(SubAreaKind kind);

  /// Ключ поля формы для ошибки (`sheet_area`, `empty_area`, …).
  String subAreaField(SubAreaKind kind);

  /// Все фруктовые зоны формы: (площадь, полигон).
  List<(double, List<Coordinate>?)> get subAreaZones;

  /// Зона, которая сейчас в шторке; null — шторка не открыта.
  int? get subAreaEditingIndex;

  /// Ключ поля списка зон для ошибки (`fruit` в создании,
  /// `fruit_areas` в правке).
  String get subAreaZonesField;

  /// Зоны, кроме правимой в шторке.
  Iterable<(double, List<Coordinate>?)> get subAreaFruitZones sync* {
    final zones = subAreaZones;
    for (var i = 0; i < zones.length; i++) {
      if (i != subAreaEditingIndex) yield zones[i];
    }
  }

  String subAreaFail(String field, String message);
  void subAreaClearError(String field);

  /// Полигоны вида сверх первого (на сервере их может быть несколько —
  /// из веба). Мобилка их не правит, но учитывает в проверках.
  List<List<Coordinate>> subAreaExtra(SubAreaKind kind) => const [];

  /// Несколько полигонов одного вида: рисунок и «Öçiriş» закрыты, иначе
  /// правка отправила бы один полигон вместо всех.
  bool subAreaLocked(SubAreaKind kind) => subAreaExtra(kind).isNotEmpty;

  // ===== Состояние =====

  List<Coordinate>? emptyAreaPolygon;
  List<Coordinate>? notUsableAreaPolygon;

  /// Полигон зоны, которая сейчас в шторке мевы (добавление или правка).
  List<Coordinate>? sheetPolygon;

  final Map<SubAreaKind, double> _entered = {};

  /// Идёт проверка GPS или открыт экран рисования: второе нажатие не
  /// открывает второй экран.
  bool subAreaBusy = false;

  void setSubAreaBusy(bool value) {
    subAreaBusy = value;
    notifyListeners();
  }

  static String subAreaTitle(SubAreaKind kind) => switch (kind) {
        SubAreaKind.fruit => "Ekilgan yer maydoni",
        SubAreaKind.empty => "Oçiq maydon",
        SubAreaKind.notUsable => "Foydalanişga yaroqsiz maydon",
      };

  List<Coordinate>? subAreaPolygon(SubAreaKind kind) => switch (kind) {
        SubAreaKind.fruit => sheetPolygon,
        SubAreaKind.empty => emptyAreaPolygon,
        SubAreaKind.notUsable => notUsableAreaPolygon,
      };

  void _setPolygon(SubAreaKind kind, List<Coordinate>? p) => switch (kind) {
        SubAreaKind.fruit => sheetPolygon = p,
        SubAreaKind.empty => emptyAreaPolygon = p,
        SubAreaKind.notUsable => notUsableAreaPolygon = p,
      };

  bool hasSubArea(SubAreaKind kind) => subAreaPolygon(kind) != null;

  /// Число, введённое до рисунка («Kiritilgan»).
  double? enteredHa(SubAreaKind kind) => _entered[kind];

  /// Площадь нарисованного полигона («Çizilgan»).
  double? drawnHa(SubAreaKind kind) {
    final p = subAreaPolygon(kind);
    return p == null ? null : polygonAreaHa(_latLng(p));
  }

  /// Контур парами (lat, lng) — для проверки «рядом с плантацией».
  List<(double, double)> get subAreaContourPairs => [
        for (final c in subAreaContour)
          if (c.latitude != null && c.longitude != null)
            (c.latitude!, c.longitude!),
      ];

  /// Шторка мевы открыта для зоны с [polygon] (или для новой — null):
  /// «Kiritilgan» прежней зоны не переносится.
  void resetSheetSubArea(List<Coordinate>? polygon) {
    sheetPolygon = polygon;
    _entered.remove(SubAreaKind.fruit);
  }

  // ===== Действия =====

  /// Запрос на рисование; null — ошибка уже у поля.
  SubAreaRequest? subAreaRequest(SubAreaKind kind) {
    final field = subAreaField(kind);
    subAreaClearError(field);
    final contour = _latLng(subAreaContour);
    if (contour.length < 3) {
      subAreaFail(field, "Plantatsiya çegarasi yöq — avval çegarani çizing");
      return null;
    }
    final value = _num(subAreaController(kind));
    if (value == null || value <= 0) {
      subAreaFail(field, "Avval maydonni kiriting");
      return null;
    }
    final contourHa = _contourHa(contour);
    final others = _otherAreasHa(kind);
    if (others + value > contourHa) {
      subAreaFail(field, "Maydonlar yiğindisi plantatsiya maydonidan katta");
      return null;
    }
    // «Qayta çiziş»: в поле уже площадь рисунка — «Kiritilgan» не трогаем.
    if (!hasSubArea(kind)) _entered[kind] = value;
    final current = subAreaPolygon(kind);
    return SubAreaRequest(
      kind: kind,
      title: subAreaTitle(kind),
      contour: contour,
      others: _others(kind),
      otherAreasHa: others,
      contourHa: contourHa,
      initial: current == null ? null : _latLng(current),
      enteredHa: _entered[kind] ?? value,
    );
  }

  /// Рисунок готов: полигон сохраняется, в поле — его площадь.
  void applySubArea(SubAreaKind kind, List<LatLng> points) {
    // «Kiritilgan» — число до первого рисунка; «Qayta çiziş» его не трогает.
    final typed = _num(subAreaController(kind));
    if (typed != null) _entered.putIfAbsent(kind, () => typed);
    _setPolygon(kind, [
      for (final p in points)
        Coordinate(latitude: p.latitude, longitude: p.longitude),
    ]);
    subAreaController(kind).text = _haText(polygonAreaHa(points));
    subAreaClearError(subAreaField(kind));
    notifyListeners();
  }

  /// «Öçiriş»: полигона нет, поле снова вводится руками.
  void clearSubArea(SubAreaKind kind) {
    _setPolygon(kind, null);
    _entered.remove(kind);
    notifyListeners();
  }

  // ===== Черновик =====

  Map<String, dynamic> subAreaDraft() => {
        "empty_area_polygon": _toJson(emptyAreaPolygon),
        "not_usable_area_polygon": _toJson(notUsableAreaPolygon),
      };

  /// Черновик старой версии без этих ключей полигоны не трогает: иначе
  /// правка отправила бы [] и удалила полигон на сервере.
  void restoreSubAreaDraft(Map<String, dynamic> data) {
    if (data.containsKey("empty_area_polygon")) {
      emptyAreaPolygon = coordinatesFromJson(data["empty_area_polygon"]);
    }
    if (data.containsKey("not_usable_area_polygon")) {
      notUsableAreaPolygon =
          coordinatesFromJson(data["not_usable_area_polygon"]);
    }
  }

  static List<Map<String, dynamic>>? _toJson(List<Coordinate>? p) =>
      p == null ? null : [for (final c in p) c.toJson()];

  static List<Coordinate>? coordinatesFromJson(dynamic raw) => raw is List
      ? [
          for (final c in raw.whereType<Map>())
            Coordinate.fromJson(Map<String, dynamic>.from(c))
        ]
      : null;

  // ===== Внутреннее =====

  /// Сумма остальных участков: фрукты (все зоны, они — fruit_areas),
  /// открытая и непригодная земля. Числа из полей — рисунок их обновляет.
  double _otherAreasHa(SubAreaKind kind) {
    var sum = 0.0;
    for (final (area, polygon) in subAreaFruitZones) {
      sum += _areaHa(area, polygon);
    }
    for (final k in [SubAreaKind.empty, SubAreaKind.notUsable]) {
      if (k != kind) sum += _fieldHa(k);
    }
    return sum;
  }

  /// Площадь контура для суммы: участки считаются [polygonAreaHa], а
  /// площадь с бэка (правка) — геодезически, на ~0,1% меньше. Берём
  /// большую: участок во весь контур не должен «не помещаться».
  double _contourHa(List<LatLng> contour) =>
      max(subAreaContourHa ?? 0, polygonAreaHa(contour));

  /// Нарисованный участок — точная площадь полигона (поле округлено до
  /// сотых), иначе введённое число.
  static double _areaHa(double area, List<Coordinate>? polygon) =>
      polygon == null ? area : polygonAreaHa(_latLng(polygon));

  double _fieldHa(SubAreaKind kind) {
    final p = subAreaPolygon(kind);
    if (p == null) return _num(subAreaController(kind)) ?? 0;
    var sum = 0.0;
    for (final q in [p, ...subAreaExtra(kind)]) {
      sum += polygonAreaHa(_latLng(q));
    }
    return sum;
  }

  /// Перед отправкой формы: все нарисованные участки вместе — внутри
  /// контура, друг на друга не налезают, сумма не больше контура.
  /// Ловит и то, что ускользнуло при рисовании (смахнутая шторка и т. п.).
  (String, String)? validateAllSubAreas() {
    final drawn = <(String, List<LatLng>)>[
      for (final (_, p) in subAreaZones)
        if (p != null) (subAreaZonesField, _latLng(p)),
      if (emptyAreaPolygon != null) ('empty_area', _latLng(emptyAreaPolygon!)),
      if (notUsableAreaPolygon != null)
        ('not_usable_area', _latLng(notUsableAreaPolygon!)),
      for (final p in subAreaExtra(SubAreaKind.empty))
        ('empty_area', _latLng(p)),
      for (final p in subAreaExtra(SubAreaKind.notUsable))
        ('not_usable_area', _latLng(p)),
    ];
    if (drawn.isEmpty) return null;
    final contour = _latLng(subAreaContour);
    for (final (field, p) in drawn) {
      if (!isInsideContour(p, contour)) {
        return (field, "Maydon plantatsiya çegarasidan çiqib ketgan");
      }
    }
    for (var i = 0; i < drawn.length; i++) {
      for (var j = i + 1; j < drawn.length; j++) {
        if (polygonsOverlap(drawn[i].$2, drawn[j].$2,
            toleranceMeters: subAreaToleranceMeters)) {
          return (drawn[i].$1, "Maydon boşqa maydon bilan kesişmoqda");
        }
      }
    }
    var sum = _fieldHa(SubAreaKind.empty) + _fieldHa(SubAreaKind.notUsable);
    for (final (area, p) in subAreaZones) {
      sum += _areaHa(area, p);
    }
    if (sum > _contourHa(contour)) {
      return (
        subAreaZonesField,
        "Maydonlar yiğindisi plantatsiya maydonidan katta bölişi mumkin emas"
      );
    }
    return null;
  }

  List<(SubAreaKind, List<LatLng>)> _others(SubAreaKind kind) => [
        for (final (_, p) in subAreaFruitZones)
          if (p != null) (SubAreaKind.fruit, _latLng(p)),
        for (final k in [SubAreaKind.empty, SubAreaKind.notUsable]) ...[
          if (k != kind && subAreaPolygon(k) != null)
            (k, _latLng(subAreaPolygon(k)!)),
          for (final p in subAreaExtra(k)) (k, _latLng(p)),
        ],
      ];

  static List<LatLng> _latLng(List<Coordinate> p) => [
        for (final c in p)
          if (c.latitude != null && c.longitude != null)
            LatLng(c.latitude!, c.longitude!),
      ];

  static double? _num(TextEditingController c) => double.tryParse(
      c.text.replaceAll(' ', '').replaceAll(' ', '').replaceAll(',', '.'));

  /// Площадь для поля: до сотых, с запятой, без хвостовых нулей.
  static String _haText(double ha) {
    var s = ha.toStringAsFixed(2);
    if (s.contains('.')) {
      s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    return s.replaceAll('.', ',');
  }
}
