import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:agro_employee_public/src/feature/google_map/map_geometry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

const _nb = '\u00A0';

// ~1 m по широте и долготе (на 41°) — для квадратов в метрах.
const _mLat = 1 / 111320.0;
const _mLng = 1 / 84000.0;

List<LatLng> _square(double x0, double y0, double size) => [
      LatLng(41 + y0 * _mLat, 69 + x0 * _mLng),
      LatLng(41 + y0 * _mLat, 69 + (x0 + size) * _mLng),
      LatLng(41 + (y0 + size) * _mLat, 69 + (x0 + size) * _mLng),
      LatLng(41 + (y0 + size) * _mLat, 69 + x0 * _mLng),
    ];

void main() {
  test('meters, km, amounts in uz format', () {
    expect(formatMeters(1234.567), '1${_nb}235${_nb}m');
    expect(formatMeters(12.34), '12${_nb}m');
    expect(formatKm(1), '1${_nb}km');
    expect(formatKm(0.5), '0,5${_nb}km');
    expect(formatAmount(1234567.5), '1${_nb}234${_nb}567,5');
    expect(formatAmount(1500.0), '1${_nb}500');
    expect(formatAmount('12500'), '12${_nb}500');
    expect(formatAmount(null), '—');
    expect(formatAmount('abc'), '—');
  });

  group('drawn contour', () {
    test('bow-tie is self-intersecting, square is not', () {
      final sq = _square(0, 0, 100);
      expect(isSelfIntersecting(sq), isFalse);
      expect(isSelfIntersecting([sq[0], sq[2], sq[1], sq[3]]), isTrue);
    });

    test('shared edge is not overlap, real overlap is', () {
      final neighbour = _square(0, 0, 100);
      // Смежный справа, левая сторона — на правой стороне соседа.
      expect(polygonsOverlap(_square(100, 0, 100), neighbour), isFalse);
      // Касание с погрешностью float/прилипания (0,2 m внутрь).
      expect(polygonsOverlap(_square(99.8, 10, 50), neighbour), isFalse);
      // Заходит на 10 m.
      expect(polygonsOverlap(_square(90, 10, 50), neighbour), isTrue);
      // Целиком внутри.
      expect(polygonsOverlap(_square(20, 20, 10), neighbour), isTrue);
      // Целиком снаружи.
      expect(polygonsOverlap(_square(300, 0, 50), neighbour), isFalse);
      // Нижняя половина соседа: все вершины на его границе.
      expect(
          polygonsOverlap([
            neighbour[0],
            neighbour[1],
            LatLng(41 + 50 * _mLat, 69 + 100 * _mLng),
            LatLng(41 + 50 * _mLat, 69),
          ], neighbour),
          isTrue);
      // Полный дубль по углам соседа.
      expect(polygonsOverlap(neighbour, neighbour), isTrue);
    });
  });
}
