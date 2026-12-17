import 'package:agro_employee_public/src/feature/google_map/map_geometry.dart';
import 'package:agro_employee_public/src/core/utils/geo_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

// ~1 m по широте и долготе (на 41°) — для квадратов в метрах.
const _mLat = 1 / 111320.0;
const _mLng = 1 / 84000.0;

LatLng _p(double x, double y) => LatLng(41 + y * _mLat, 69 + x * _mLng);

List<LatLng> _square(double x0, double y0, double size) => [
      _p(x0, y0),
      _p(x0 + size, y0),
      _p(x0 + size, y0 + size),
      _p(x0, y0 + size),
    ];

void main() {
  final contour = _square(0, 0, 100); // ~1 га

  test('polygonAreaHa: квадрат 100×100 м ≈ 1 га', () {
    expect(polygonAreaHa(contour), closeTo(1.0, 0.02));
    expect(polygonAreaHa(contour.take(2).toList()), 0);
  });

  test('isInsideContour: внутри, касание вершины, выход на 2 м', () {
    expect(isInsideContour(_square(10, 10, 30), contour), isTrue);
    // Общая вершина с контуром — касание, не выход.
    expect(isInsideContour(_square(0, 0, 30), contour), isTrue);
    expect(isInsideContour(_square(80, 10, 22), contour), isFalse);
  });

  group('snapSubAreaPoint: углы и линии контура и соседей', () {
    final neighbour = _square(50, 10, 30); // участок 30×30 м внутри контура
    LatLng snap(LatLng p) =>
        snapSubAreaPoint(p, contour: contour, others: [neighbour]);
    double toEdge(LatLng p, List<LatLng> poly) =>
        GeoUtils.nearestPointOnPolygonEdge(p.latitude, p.longitude,
            [for (final q in poly) (q.latitude, q.longitude)]).$2;
    bool inside(LatLng p, List<LatLng> poly) => GeoUtils.isPointInPolygon(
        p.latitude,
        p.longitude,
        [for (final q in poly) (q.latitude, q.longitude)]);

    test('у угла контура — ровно угол', () {
      expect(snap(_p(101.5, 101.5)), contour[2]);
    });

    test('у угла соседа — ровно его угол', () {
      expect(snap(_p(49, 9)), neighbour[0]);
    });

    test('у линии контура изнутри и снаружи — 1 см внутри', () {
      for (final p in [_p(30, 98.5), _p(30, 101.5)]) {
        final s = snap(p);
        expect(inside(s, contour), isTrue);
        expect(toEdge(s, contour), closeTo(0.01, 0.005));
      }
    });

    test('у линии соседа — 1 см снаружи соседа', () {
      final s = snap(_p(48.5, 25));
      expect(inside(s, neighbour), isFalse);
      expect(toEdge(s, neighbour), closeTo(0.01, 0.005));
    });

    test('за контуром далеко от линии — на линию, 1 см внутри', () {
      final s = snap(_p(30, 125));
      expect(inside(s, contour), isTrue);
      expect(toEdge(s, contour), closeTo(0.01, 0.005));
      expect(
          GeoUtils.haversineMeters(s.latitude, s.longitude,
              _p(30, 100).latitude, _p(30, 100).longitude),
          lessThan(0.05));
    });

    test('за углом контура далеко — ровно угол', () {
      expect(snap(_p(130, 130)), contour[2]);
    });

    test('точка внутри соседа — на его границу, 1 см снаружи', () {
      final s = snap(_p(62, 25));
      expect(inside(s, neighbour), isFalse);
      expect(inside(s, contour), isTrue);
      expect(toEdge(s, neighbour), closeTo(0.01, 0.005));
    });

    test('за контуром у соседа, что доходит до края, — не внутрь соседа', () {
      final edgeZone = _square(60, 50, 40); // x 60..100 — до края контура
      final s =
          snapSubAreaPoint(_p(120, 70), contour: contour, others: [edgeZone]);
      // Общий угол соседа и контура — касание, бэк его пропускает.
      expect(s == edgeZone[1] || s == edgeZone[2], isTrue,
          reason: '$s не угол соседа');
    });

    test('точки за контуром и внутри соседа у края — участок проходит проверку',
        () {
      final edgeZone = _square(60, 50, 40);
      LatLng snapZ(LatLng p) =>
          snapSubAreaPoint(p, contour: contour, others: [edgeZone]);
      final area = [
        snapZ(_p(70, 20)),
        snapZ(_p(120, 20)), // за контуром
        snapZ(_p(120, 70)), // за контуром напротив соседа
        snapZ(_p(70, 60)), // внутри соседа
      ];
      expect(
          validateSubArea(
            area: area,
            contour: contour,
            exclusiveOthers: [edgeZone],
            otherAreasHa: polygonAreaHa(edgeZone),
            contourHa: polygonAreaHa(contour),
          ),
          isNull);
    });

    test('далеко от линий и углов — без изменений', () {
      final far = _p(20, 60);
      expect(snap(far), far);
    });

    test('участок вплотную к соседу по прилипшим точкам — проверку проходит',
        () {
      final area = [
        snap(_p(20, 10.5)),
        snap(_p(48.6, 10.5)),
        snap(_p(48.6, 39.5)),
        snap(_p(20, 39.5)),
      ];
      expect(
          validateSubArea(
            area: area,
            contour: contour,
            exclusiveOthers: [neighbour],
            otherAreasHa: polygonAreaHa(neighbour),
            contourHa: polygonAreaHa(contour),
          ),
          isNull);
    });
  });

  group('validateSubArea', () {
    String? check(List<LatLng> area,
            {List<List<LatLng>> others = const [], double otherHa = 0}) =>
        validateSubArea(
          area: area,
          contour: contour,
          exclusiveOthers: others,
          otherAreasHa: otherHa,
          contourHa: polygonAreaHa(contour),
        );

    test('меньше 3 точек', () {
      expect(check(_square(10, 10, 10).take(2).toList()),
          "Kamida 3 ta nuqta qöying");
    });

    test('самопересечение', () {
      final bow = [_p(10, 10), _p(40, 40), _p(40, 10), _p(10, 40)];
      expect(check(bow), "Çegara öz-özini kesib ötmoqda");
    });

    test('выход за контур', () {
      expect(check(_square(80, 10, 22)),
          "Maydon plantatsiya çegarasidan çiqib ketgan");
    });

    test('пересечение с другим участком', () {
      expect(check(_square(10, 10, 30), others: [_square(30, 30, 30)]),
          "Maydon boşqa maydon bilan kesişmoqda");
    });

    test('сумма больше контура', () {
      expect(check(_square(10, 10, 30), otherHa: 0.95),
          "Maydonlar yiğindisi plantatsiya maydonidan katta bölişi mumkin emas");
    });

    test('корректный участок', () {
      expect(check(_square(10, 10, 30), others: [_square(50, 50, 30)]), isNull);
    });
  });

  group('без допусков, как на бэке', () {
    test('участки, налезающие на 0,3 м, — пересечение', () {
      expect(
          validateSubArea(
            area: _square(10, 10, 30),
            contour: contour,
            exclusiveOthers: [_square(39.7, 10, 30)],
            otherAreasHa: 0,
            contourHa: polygonAreaHa(contour),
          ),
          "Maydon boşqa maydon bilan kesişmoqda");
    });

    test('вершина в 3 см за контуром — выход', () {
      final area = [_p(10, 10), _p(100.03, 10), _p(10, 40)];
      expect(isInsideContour(area, contour), isFalse);
    });

    test('общая сторона по вершинам контура — не пересечение', () {
      expect(
          validateSubArea(
            area: [_p(0, 0), _p(50, 0), _p(50, 100), _p(0, 100)],
            contour: contour,
            exclusiveOthers: [
              [_p(50, 0), _p(100, 0), _p(100, 100), _p(50, 100)]
            ],
            otherAreasHa: 0,
            contourHa: polygonAreaHa(contour),
          ),
          isNull);
    });
  });
}
