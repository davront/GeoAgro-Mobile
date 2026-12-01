import 'dart:math';
import 'dart:ui';

import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/utils/geo_utils.dart';

/// Касание и общая граница — не наложение: вершина, прилипшая к чужому
/// ребру (snap-to-edge), лежит на нём с погрешностью float.
const double overlapToleranceMeters = 0.5;

/// Контуры заходят друг на друга глубже [overlapToleranceMeters].
bool polygonsOverlap(List<LatLng> polygon1, List<LatLng> polygon2) {
  if (polygon1.length < 3 || polygon2.length < 3) return false;
  final origin = polygon1.first;
  final a = [for (final p in polygon1) _toMeters(p, origin)];
  final b = [for (final p in polygon2) _toMeters(p, origin)];

  // Стороны пересекаются насквозь
  for (var i = 0; i < a.length; i++) {
    for (var j = 0; j < b.length; j++) {
      if (_segmentsCross(
          a[i], a[(i + 1) % a.length], b[j], b[(j + 1) % b.length])) {
        return true;
      }
    }
  }

  // Наложение без сквозных пересечений (вершины на чужой границе после
  // snap-to-edge, полный дубль): вершина, середина стороны или центр
  // глубоко внутри чужого.
  return _probes(polygon1).any((p) => _isDeepInside(p, polygon2)) ||
      _probes(polygon2).any((p) => _isDeepInside(p, polygon1));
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

bool _isDeepInside(LatLng p, List<LatLng> polygon) {
  final coords = [for (final q in polygon) (q.latitude, q.longitude)];
  if (!GeoUtils.isPointInPolygon(p.latitude, p.longitude, coords)) {
    return false;
  }
  final (_, toEdge) =
      GeoUtils.nearestPointOnPolygonEdge(p.latitude, p.longitude, coords);
  return toEdge > overlapToleranceMeters;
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
bool _segmentsCross(Offset p1, Offset p2, Offset p3, Offset p4) {
  const eps = overlapToleranceMeters;
  final d1 = _side(p3, p4, p1), d2 = _side(p3, p4, p2);
  final d3 = _side(p1, p2, p3), d4 = _side(p1, p2, p4);
  if (d1.abs() <= eps || d2.abs() <= eps) return false;
  if (d3.abs() <= eps || d4.abs() <= eps) return false;
  return (d1 > 0) != (d2 > 0) && (d3 > 0) != (d4 > 0);
}
