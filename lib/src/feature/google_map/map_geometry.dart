import 'dart:math';
import 'dart:ui';

import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/utils/geo_utils.dart';

/// Касание и общая граница — не наложение: вершина, прилипшая к чужому
/// ребру (snap-to-edge), лежит на нём с погрешностью float.
const double overlapToleranceMeters = 0.5;

/// Контуры заходят друг на друга глубже [toleranceMeters]. Для соседних
/// плантаций — [overlapToleranceMeters] (точки прилипают к их рёбрам),
/// для участков внутри плантации — почти ноль, как на бэке.
bool polygonsOverlap(List<LatLng> polygon1, List<LatLng> polygon2,
    {double toleranceMeters = overlapToleranceMeters}) {
  if (polygon1.length < 3 || polygon2.length < 3) return false;
  final origin = polygon1.first;
  final a = [for (final p in polygon1) _toMeters(p, origin)];
  final b = [for (final p in polygon2) _toMeters(p, origin)];

  // Стороны пересекаются насквозь
  for (var i = 0; i < a.length; i++) {
    for (var j = 0; j < b.length; j++) {
      if (_segmentsCross(a[i], a[(i + 1) % a.length], b[j],
          b[(j + 1) % b.length], toleranceMeters)) {
        return true;
      }
    }
  }

  // Наложение без сквозных пересечений (вершины на чужой границе после
  // snap-to-edge, полный дубль): вершина, середина стороны или центр
  // глубоко внутри чужого.
  return _probes(polygon1)
          .any((p) => _isDeepInside(p, polygon2, toleranceMeters)) ||
      _probes(polygon2).any((p) => _isDeepInside(p, polygon1, toleranceMeters));
}

/// Вершины, середины сторон и центр вершин (если он внутри своего контура —
/// у вогнутого может оказаться снаружи).
Iterable<LatLng> _probes(List<LatLng> p) sync* {
  yield* p;
  for (var i = 0; i < p.length; i++) {
    final q = p[(i + 1) % p.length];
    yield LatLng(
        (p[i].latitude + q.latitude) / 2, (p[i].longitude + q.longitude) / 2);
  }
  final c = LatLng(
    p.fold(0.0, (s, e) => s + e.latitude) / p.length,
    p.fold(0.0, (s, e) => s + e.longitude) / p.length,
  );
  if (GeoUtils.isPointInPolygon(c.latitude, c.longitude,
      [for (final q in p) (q.latitude, q.longitude)])) {
    yield c;
  }
}

/// Контур «бантиком»: несоседние стороны пересекаются, площадь неверна.
bool isSelfIntersecting(List<LatLng> points) {
  final n = points.length;
  if (n < 4) return false;
  final m = [for (final p in points) _toMeters(p, points.first)];
  for (var i = 0; i < n; i++) {
    for (var j = i + 2; j < n; j++) {
      // Последняя сторона соседствует с первой через замыкание.
      if (i == 0 && j == n - 1) continue;
      if (_segmentsCross(m[i], m[i + 1], m[j], m[(j + 1) % n])) return true;
    }
  }
  return false;
}

bool _isDeepInside(LatLng p, List<LatLng> polygon, double toleranceMeters) {
  final coords = [for (final q in polygon) (q.latitude, q.longitude)];
  if (!GeoUtils.isPointInPolygon(p.latitude, p.longitude, coords)) {
    return false;
  }
  final (_, toEdge) =
      GeoUtils.nearestPointOnPolygonEdge(p.latitude, p.longitude, coords);
  return toEdge > toleranceMeters;
}

/// Локальная плоскость в метрах вокруг [origin] — хватает на участок.
Offset _toMeters(LatLng p, LatLng origin) => Offset(
      (p.longitude - origin.longitude) *
          111320.0 *
          cos(origin.latitude * pi / 180),
      (p.latitude - origin.latitude) * 111320.0,
    );

/// Расстояние со знаком от [p] до прямой (s1, s2), в метрах.
double _side(Offset s1, Offset s2, Offset p) {
  final d = s2 - s1;
  final len = d.distance;
  if (len == 0) return (p - s1).distance;
  return (d.dx * (p.dy - s1.dy) - d.dy * (p.dx - s1.dx)) / len;
}

/// Отрезки пересекаются насквозь: каждый конец по свою сторону чужой
/// прямой и дальше допуска от неё. Конец на чужом ребре — касание.
bool _segmentsCross(Offset p1, Offset p2, Offset p3, Offset p4,
    [double eps = overlapToleranceMeters]) {
  final d1 = _side(p3, p4, p1), d2 = _side(p3, p4, p2);
  final d3 = _side(p1, p2, p3), d4 = _side(p1, p2, p4);
  if (d1.abs() <= eps || d2.abs() <= eps) return false;
  if (d3.abs() <= eps || d4.abs() <= eps) return false;
  return (d1 > 0) != (d2 > 0) && (d3 > 0) != (d4 > 0);
}

// ===== Участки внутри плантации (GA-32) =====

/// Площадь контура в гектарах: Гаусс по градусам, перевод на средней широте.
double polygonAreaHa(List<LatLng> points) {
  if (points.length < 3) return 0;
  final pts = List<LatLng>.of(points);
  // Замыкающая точка (повтор первой) площадь не меняет — отбрасываем.
  if (pts.length > 3 && pts.first == pts.last) pts.removeLast();
  final n = pts.length;
  var area = 0.0;
  for (var i = 0; i < n; i++) {
    final j = (i + 1) % n;
    area += pts[i].longitude * pts[j].latitude;
    area -= pts[j].longitude * pts[i].latitude;
  }
  final avgLat = pts.fold(0.0, (s, p) => s + p.latitude) / n;
  final m2 = area.abs() / 2 * 111320.0 * (111320.0 * cos(avgLat * pi / 180));
  return m2 / 10000;
}

/// Бэк не даёт допуска на выход за контур: «на границе» — только то, что
/// лежит на ней с погрешностью float (вершины, прилипшие к контуру).
const double subAreaToleranceMeters = 0.001;

/// Участок целиком внутри контура; касаться границы можно.
bool isInsideContour(List<LatLng> area, List<LatLng> contour) {
  if (area.length < 3 || contour.length < 3) return false;
  final coords = [for (final q in contour) (q.latitude, q.longitude)];
  bool insideOrOn(LatLng p) {
    if (GeoUtils.isPointInPolygon(p.latitude, p.longitude, coords)) {
      return true;
    }
    final (_, toEdge) =
        GeoUtils.nearestPointOnPolygonEdge(p.latitude, p.longitude, coords);
    return toEdge <= subAreaToleranceMeters;
  }

  // Вершины и середины сторон: у вогнутого контура сторона между двумя
  // внутренними вершинами может выйти наружу.
  for (var i = 0; i < area.length; i++) {
    final a = area[i], b = area[(i + 1) % area.length];
    final mid =
        LatLng((a.latitude + b.latitude) / 2, (a.longitude + b.longitude) / 2);
    if (!insideOrOn(a) || !insideOrOn(mid)) return false;
  }

  final origin = contour.first;
  final s = [for (final p in area) _toMeters(p, origin)];
  final c = [for (final p in contour) _toMeters(p, origin)];
  for (var i = 0; i < s.length; i++) {
    for (var j = 0; j < c.length; j++) {
      if (_segmentsCross(s[i], s[(i + 1) % s.length], c[j],
          c[(j + 1) % c.length], subAreaToleranceMeters)) {
        return false;
      }
    }
  }
  return true;
}

/// Прилипание точки участка (GA-32), радиус [radiusMeters]:
/// 1. к углу контура или соседнего участка — ровно в него: общий угол бэк
///    считает касанием;
/// 2. к линии контура или соседа — на неё со сдвигом [offsetMeters] внутрь
///    контура и наружу от соседа: вычисленная точка из-за округления может
///    оказаться на миллиметр за линией, а бэк допусков не даёт.
///
/// Точка за контуром встаёт на ближайшую его точку при любом расстоянии:
/// участок не выходит за плантацию. Точка внутри другого участка — на
/// ближайшее место его границы снаружи (или на общий угол).
LatLng snapSubAreaPoint(
  LatLng p, {
  required List<LatLng> contour,
  required List<List<LatLng>> others,
  double radiusMeters = 3,
  double offsetMeters = 0.01,
}) {
  final snapped = _snapToLines(p,
      contour: contour,
      others: others,
      radiusMeters: radiusMeters,
      offsetMeters: offsetMeters);
  return _allowed(snapped, contour, others)
      ? snapped
      : _nearestAllowed(p, contour, others, offsetMeters) ?? snapped;
}

/// Миллиметр: точка на линии — касание, не выход и не наложение.
const _touchMeters = 0.001;

double _edgeDistance(LatLng q, List<LatLng> poly) =>
    GeoUtils.nearestPointOnPolygonEdge(q.latitude, q.longitude,
        [for (final v in poly) (v.latitude, v.longitude)]).$2;

bool _inPolygon(LatLng q, List<LatLng> poly) => GeoUtils.isPointInPolygon(
    q.latitude, q.longitude, [for (final v in poly) (v.latitude, v.longitude)]);

/// Внутри контура (или на нём) и не внутри другого участка.
bool _allowed(LatLng q, List<LatLng> contour, List<List<LatLng>> others) {
  if (contour.length >= 3 &&
      !_inPolygon(q, contour) &&
      _edgeDistance(q, contour) > _touchMeters) {
    return false;
  }
  for (final o in others) {
    if (o.length >= 3 &&
        _inPolygon(q, o) &&
        _edgeDistance(q, o) > _touchMeters) {
      return false;
    }
  }
  return true;
}

/// Ближайшая к [p] допустимая точка на линиях контура и участков: их углы
/// как есть или проекция со сдвигом [offsetMeters] в свободную сторону.
/// ponytail: перебор всех сторон — участков единицы, точек десятки.
LatLng? _nearestAllowed(LatLng p, List<LatLng> contour,
    List<List<LatLng>> others, double offsetMeters) {
  final origin = p;
  final pm = _toMeters(p, origin);
  LatLng? best;
  var bestDist = double.infinity;
  void consider(LatLng q, double d) {
    if (d < bestDist && _allowed(q, contour, others)) {
      best = q;
      bestDist = d;
    }
  }

  for (final poly in [contour, ...others]) {
    if (poly.length < 2) continue;
    final m = [for (final q in poly) _toMeters(q, origin)];
    for (var i = 0; i < m.length; i++) {
      consider(poly[i], m[i].distance);
      final a = m[i], b = m[(i + 1) % m.length];
      final ab = b - a;
      final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
      if (len2 == 0) continue;
      final t =
          (((pm - a).dx * ab.dx + (pm - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
      // Конец стороны — это вершина, она уже учтена как есть.
      if (t == 0 || t == 1) continue;
      final proj = a + ab * t;
      final n = Offset(-ab.dy, ab.dx) / ab.distance;
      for (final o in [proj + n * offsetMeters, proj - n * offsetMeters]) {
        consider(_fromMeters(o, origin), o.distance);
      }
    }
  }
  return best;
}

LatLng _snapToLines(
  LatLng p, {
  required List<LatLng> contour,
  required List<List<LatLng>> others,
  double radiusMeters = 3,
  double offsetMeters = 0.01,
}) {
  LatLng? corner;
  var cornerDist = radiusMeters;
  for (final v in [...contour, for (final o in others) ...o]) {
    final d = GeoUtils.haversineMeters(
        p.latitude, p.longitude, v.latitude, v.longitude);
    if (d <= cornerDist) {
      corner = v;
      cornerDist = d;
    }
  }
  if (corner != null) return corner;

  final outside = contour.length >= 3 &&
      !GeoUtils.isPointInPolygon(p.latitude, p.longitude,
          [for (final q in contour) (q.latitude, q.longitude)]);
  final origin = p;
  final pm = _toMeters(p, origin);
  Offset? best;
  LatLng? bestVertex; // вершина контура как есть, без пересчёта
  var bestDist = outside ? double.infinity : radiusMeters;
  for (final (poly, inward) in [
    (contour, true),
    // Снаружи — только контур: линия соседа не вернула бы точку внутрь.
    if (!outside)
      for (final o in others) (o, false),
  ]) {
    if (poly.length < 2) continue;
    final m = [for (final q in poly) _toMeters(q, origin)];
    for (var i = 0; i < m.length; i++) {
      final a = m[i], b = m[(i + 1) % m.length];
      final ab = b - a;
      final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
      if (len2 == 0) continue;
      final t =
          (((pm - a).dx * ab.dx + (pm - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
      final proj = a + ab * t;
      final d = (pm - proj).distance;
      if (d > bestDist) continue;
      // Ближе всего угол контура — в него: сдвиг вдоль одной стороны мог бы
      // остаться за соседней.
      if (outside && (t == 0 || t == 1)) {
        bestVertex = poly[t == 0 ? i : (i + 1) % poly.length];
        best = null;
        bestDist = d;
        continue;
      }
      // Сдвиг по нормали в сторону, где точка внутри контура / вне соседа.
      final n = Offset(-ab.dy, ab.dx) / ab.distance;
      final coords = [for (final q in poly) (q.latitude, q.longitude)];
      bool inPoly(Offset o) {
        final ll = _fromMeters(o, origin);
        return GeoUtils.isPointInPolygon(ll.latitude, ll.longitude, coords);
      }

      final plus = proj + n * offsetMeters;
      final wanted = inPoly(plus) == inward;
      best = wanted ? plus : proj - n * offsetMeters;
      bestVertex = null;
      bestDist = d;
    }
  }
  if (bestVertex != null) return bestVertex;
  return best == null ? p : _fromMeters(best, origin);
}

/// Обратное к [_toMeters].
LatLng _fromMeters(Offset o, LatLng origin) => LatLng(
      origin.latitude + o.dy / 111320.0,
      origin.longitude + o.dx / (111320.0 * cos(origin.latitude * pi / 180)),
    );

/// Проверки участка до отправки — те же, что делает бэк. null — всё верно.
/// [exclusiveOthers] — участки, с которыми нельзя пересекаться (фрукты,
/// открытая и непригодная земля), [otherAreasHa] — их сумма.
String? validateSubArea({
  required List<LatLng> area,
  required List<LatLng> contour,
  required List<List<LatLng>> exclusiveOthers,
  required double otherAreasHa,
  required double contourHa,
}) {
  if (area.length < 3) return "Kamida 3 ta nuqta qöying";
  if (isSelfIntersecting(area)) return "Çegara öz-özini kesib ötmoqda";
  if (!isInsideContour(area, contour)) {
    return "Maydon plantatsiya çegarasidan çiqib ketgan";
  }
  if (exclusiveOthers.any((o) =>
      polygonsOverlap(area, o, toleranceMeters: subAreaToleranceMeters))) {
    return "Maydon boşqa maydon bilan kesişmoqda";
  }
  if (otherAreasHa + polygonAreaHa(area) > contourHa) {
    return "Maydonlar yiğindisi plantatsiya maydonidan katta bölişi mumkin emas";
  }
  return null;
}
