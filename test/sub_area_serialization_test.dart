import 'package:agro_employee_public/src/data/model/plantation/edit_plantation.dart'
    show EditPlantationModel;
import 'package:agro_employee_public/src/data/model/plantation/new_plantation_model.dart';
import 'package:flutter_test/flutter_test.dart';

final _tri = [
  Coordinate(latitude: 41.0, longitude: 69.0),
  Coordinate(latitude: 41.0, longitude: 69.001),
  Coordinate(latitude: 41.001, longitude: 69.001),
];

const _triJson = [
  {"latitude": 41.0, "longitude": 69.0},
  {"latitude": 41.0, "longitude": 69.001},
  {"latitude": 41.001, "longitude": 69.001},
];

void main() {
  test('Garden: полигон фруктовой зоны уходит multipart-ключами', () {
    final json = Garden(fruitAreas: [
      FruitArea(fruit: 1, variety: 2, area: 1.5, coordinates: _tri),
      FruitArea(fruit: 1, variety: 2, area: 0.5),
      FruitArea(
          fruit: 1,
          variety: 2,
          iqtisodiysamarasiz: true,
          economicInefficientArea: 0.2,
          coordinates: _tri),
    ]).toJson();
    expect(json['fruit_areas[0][coordinates][2][latitude]'], '41.001');
    expect(json['fruit_areas[0][coordinates][0][longitude]'], '69.0');
    expect(json.keys.where((k) => k.startsWith('fruit_areas[1][coordinates]')),
        isEmpty);
    // Экономически неэффективная зона не рисуется — полигон не отправляем.
    expect(json.keys.where((k) => k.startsWith('fruit_areas[2][coordinates]')),
        isEmpty);
  });

  test('Garden: открытая и непригодная земля — список из одного полигона', () {
    final json =
        Garden(emptyAreaPolygon: _tri, notUsableAreaPolygon: _tri).toJson();
    expect(json['empty_area_polygons[0][0][longitude]'], '69.0');
    expect(json['not_usable_area_polygons[0][2][latitude]'], '41.001');

    final none = Garden().toJson();
    expect(none.keys.where((k) => k.contains('_polygons')), isEmpty);
  });

  test('EditPlantationModel: разбор *_polygons, без ключа — пусто', () {
    final m = EditPlantationModel.fromJson({
      "empty_area_polygons": [_triJson],
      "not_usable_area_polygons": [],
    });
    expect(m.emptyAreaPolygons.single.length, 3);
    expect(m.emptyAreaPolygons.single[2].latitude, 41.001);
    expect(m.notUsableAreaPolygons, isEmpty);

    final old = EditPlantationModel.fromJson({"id": 1});
    expect(old.emptyAreaPolygons, isEmpty);
    expect(old.notUsableAreaPolygons, isEmpty);
  });
}
