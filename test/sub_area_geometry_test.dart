import 'package:agro_employee_public/src/feature/google_map/map_geometry.dart';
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

  test('snapToContourVertex: в 2 м — ровно вершина, в 10 м — без изменений',
      () {
    final near = _p(101.5, 101.5);
    expect(snapToContourVertex(near, contour), contour[2]);
    final far = _p(90, 90);
    expect(snapToContourVertex(far, contour), far);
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
