import 'package:agro_employee_public/src/data/model/plantation/edit_plantation.dart';
import 'package:agro_employee_public/src/feature/google_map/map_colors.dart';
import 'package:agro_employee_public/src/feature/google_map/sub_area_polygons.dart';
import 'package:flutter_test/flutter_test.dart';

const _tri = [
  {"latitude": 41.0, "longitude": 69.0},
  {"latitude": 41.0, "longitude": 69.001},
  {"latitude": 41.001, "longitude": 69.001},
];

void main() {
  test('участки на карте плантации: зоны, открытая, непригодная', () {
    final m = EditPlantationModel.fromJson({
      "fruit_areas": [
        {"fruit": 1, "area": 1.0, "coordinates": _tri},
        {"fruit": 2, "area": 0.5}, // без рисунка — не рисуем
      ],
      "empty_area_polygons": [_tri],
      "not_usable_area_polygons": [],
    });
    final polys = subAreaPolygons(m);
    expect(polys.length, 2);
    final colors = {for (final p in polys) p.polygonId.value: p.strokeColor};
    expect(colors['sub_fruit_0'], MapColors.subFruit);
    expect(colors['sub_empty_0'], MapColors.subEmpty);
    expect(polys.every((p) => p.points.length == 3), isTrue);
  });

  test('старая плантация без участков — ничего', () {
    expect(subAreaPolygons(EditPlantationModel.fromJson({"id": 1})), isEmpty);
  });
}
