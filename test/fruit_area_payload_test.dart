import 'package:agro_employee_public/src/data/model/fruits/fruit_model.dart';
import 'package:agro_employee_public/src/data/model/fruits/fruit_verity_modell.dart';
import 'package:agro_employee_public/src/data/model/plantation/edit_plantation.dart'
    as edit;
import 'package:agro_employee_public/src/data/model/plantation/new_plantation_model.dart';
import 'package:agro_employee_public/src/feature/detail_page/vm/detail_vm.dart';
import 'package:agro_employee_public/src/feature/edit/vm/edit_vm.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Строка мевы из шторки на настоящих VM: payload create и edit разный
/// по замыслу — общий mixin его не меняет.
final _poly = [
  Coordinate(latitude: 41, longitude: 69),
  Coordinate(latitude: 41, longitude: 69.001),
  Coordinate(latitude: 41.001, longitude: 69.001),
];

Future<WidgetRef> _ref(WidgetTester tester) async {
  late WidgetRef ref;
  await tester.pumpWidget(ProviderScope(
    child: Consumer(builder: (_, r, __) {
      ref = r;
      return const SizedBox();
    }),
  ));
  return ref;
}

/// Мева, сорт, дата, площадь и схема — как после выбора в шторке.
void _fill(dynamic vm) {
  vm.setFruit(FruitModel(id: 1, name: 'Olma'));
  vm.setFruitVariety(FruitVarietyModel(id: 3, name: 'Golden', fruit: 1));
  vm.setSelectedDate2(DateTime(2020, 3, 5));
  vm.cultivatedArea.text = '1,5';
  vm.sxema1.text = '4';
  vm.sxema2.text = '2,5';
}

void main() {
  group('create (DetailVM)', () {
    testWidgets('обычная мева: год строкой, схема, вес пуст, полигон',
        (tester) async {
      final ref = await _ref(tester);
      final vm = DetailVM();
      addTearDown(vm.dispose);
      _fill(vm);
      vm.sheetPolygon = _poly;

      vm.addSelectedDetail(ref);

      final row = vm.selectedDetails.single;
      final json = row.toJson();
      expect(json['planted_year'], '2020');
      expect(json['planted_date'], '2020-03-05');
      expect(json['schema'], '4X2.5');
      expect(json['area'], 1.5);
      expect(json['weight'], isNull);
      expect(json['iqtisodiy_samarasiz'], isFalse);
      expect(row.coordinates, _poly);

      final form = Garden(fruitAreas: [row]).toJson();
      expect(form['fruit_areas[0][planted_year]'], '2020');
      expect(form['fruit_areas[0][schema]'], '4X2.5');
      expect(form.containsKey('fruit_areas[0][weight]'), isFalse);
      expect(form['fruit_areas[0][coordinates][2][latitude]'], '41.001');
      // Шторка очищена.
      expect(vm.selectedFruit, isNull);
      expect(vm.sheetPolygon, isNull);
    });

    testWidgets('вес введён — уходит числом', (tester) async {
      final ref = await _ref(tester);
      final vm = DetailVM();
      addTearDown(vm.dispose);
      _fill(vm);
      vm.tonnaController.text = '12,5';
      vm.addSelectedDetail(ref);
      expect(vm.selectedDetails.single.toJson()['weight'], 12.5);
    });

    testWidgets('iqtisodiy: без полигона, даты и схемы', (tester) async {
      final ref = await _ref(tester);
      final vm = DetailVM();
      addTearDown(vm.dispose);
      _fill(vm);
      vm.sheetPolygon = _poly;
      ref.read(vm.switchIqtisodiy.notifier).state = true;
      vm.economicInefficientAreaController.text = '0,5';

      vm.addSelectedDetail(ref);

      final row = vm.selectedDetails.single;
      expect(row.coordinates, isNull);
      expect(row.toJson()['planted_year'], isNull);
      expect(row.toJson()['economic_inefficient_area'], 0.5);
      final form = Garden(fruitAreas: [row]).toJson();
      expect(form.keys.where((k) => k.contains('coordinates')), isEmpty);
      expect(form.containsKey('fruit_areas[0][schema]'), isFalse);
    });
  });

  group('edit (EditVM)', () {
    testWidgets('обычная мева: год числом, полигон из шторки', (tester) async {
      final ref = await _ref(tester);
      ref.read(switchIqtisodiy.notifier).state = false;
      final vm = EditVM();
      addTearDown(vm.dispose);
      _fill(vm);
      vm.sheetPolygon = _poly;

      vm.addSelectedDetail(ref);

      final edit.FruitArea row = vm.selectedDetails.single;
      final json = row.toJson();
      expect(json['planted_year'], 2020);
      expect(json['planted_date'], '2020-03-05');
      expect(json['schema'], '4X2.5');
      expect(json['weight'], isNull);
      expect(json['coordinates'], [for (final c in _poly) c.toJson()]);
    });

    testWidgets('iqtisodiy: полигона нет', (tester) async {
      final ref = await _ref(tester);
      final vm = EditVM();
      addTearDown(vm.dispose);
      _fill(vm);
      vm.sheetPolygon = _poly;
      ref.read(switchIqtisodiy.notifier).state = true;
      vm.economicInefficientAreaController.text = '0,5';

      vm.addSelectedDetail(ref);

      final json = vm.selectedDetails.single.toJson();
      expect(vm.selectedDetails.single.coordinates, isNull);
      expect(json.containsKey('coordinates'), isFalse);
      expect(json['planted_year'], isNull);
      expect(json['economic_inefficient_area'], 0.5);
    });
  });
}
