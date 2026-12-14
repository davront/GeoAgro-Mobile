import 'package:agro_employee_public/src/data/model/plantation/edit_plantation.dart';
import 'package:agro_employee_public/src/data/model/plantation/new_plantation_model.dart'
    show Coordinate;
import 'package:agro_employee_public/src/feature/edit/vm/edit_vm.dart';
import 'package:agro_employee_public/src/feature/google_map/sub_area_request.dart';
import 'package:agro_employee_public/src/data/model/fruits/fruit_model.dart';
import 'package:agro_employee_public/src/data/model/fruits/fruit_verity_modell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('выключенные свитчи и очищенное поле уходят в PATCH',
      (tester) async {
    late WidgetRef ref;
    await tester.pumpWidget(ProviderScope(
      child: Consumer(builder: (_, r, __) {
        ref = r;
        return const SizedBox();
      }),
    ));

    final json = {
      "id": 1,
      "empty_area": 2.5,
      "fertility_score": 3,
      "trellises": [
        {"trellis_type": 2, "trellis_installed_area": 1.0, "trellis_count": 5}
      ],
      "subsidies": [
        {"year": 2023, "contract_number": "A1", "direction": 1, "amount": 10}
      ],
    };
    final vm = EditVM()
      ..unumdorlikValue = 3
      ..originalPlantationModel = EditPlantationModel.fromJson(json)
      ..plantationModel = EditPlantationModel.fromJson(json)
      ..selectedEditSubsidy = EditPlantationModel.fromJson(json).subsidies!;
    vm.emptyArea.clear();
    ref.read(switchTrellis.notifier).state = false;
    ref.read(switchSubsidiya.notifier).state = false;

    final body = vm.buildPatchBodyForTest(ref);
    expect(body["trellises"], isEmpty);
    expect(body.containsKey("trellises"), isTrue);
    expect(body["subsidies"], isEmpty);
    expect(body["empty_area"], 0.0);
  });

  testWidgets('GA-32: полигоны фруктовых зон не теряются при правке',
      (tester) async {
    late WidgetRef ref;
    await tester.pumpWidget(ProviderScope(
      child: Consumer(builder: (_, r, __) {
        ref = r;
        return const SizedBox();
      }),
    ));

    const square = [
      {"latitude": 41.0, "longitude": 69.0},
      {"latitude": 41.0, "longitude": 69.001},
      {"latitude": 41.001, "longitude": 69.001},
    ];
    final json = {
      "id": 1,
      "fruit_areas": [
        {"fruit": 1, "variety": 3, "area": 1.5, "coordinates": square},
        {"fruit": 2, "variety": 4, "area": 0.5},
      ],
    };
    final model = EditPlantationModel.fromJson(json);
    final vm = EditVM()
      ..unumdorlikValue = 3
      ..originalPlantationModel = model
      ..plantationModel = EditPlantationModel.fromJson(json)
      ..selectedDetails = [...model.fruitAreas!];
    final body = vm.buildPatchBodyForTest(ref);
    final fruits = body["fruit_areas"] as List;
    expect(fruits[0]["coordinates"], square);
    // Зона без полигона уходит без ключа — бэк оставляет её числом.
    expect((fruits[1] as Map).containsKey("coordinates"), isFalse);
  });

  group('GA-32 правка: открытая и непригодная земля', () {
    late WidgetRef ref;
    const tri = [
      {"latitude": 41.0, "longitude": 69.0},
      {"latitude": 41.0, "longitude": 69.001},
      {"latitude": 41.001, "longitude": 69.001},
    ];
    Future<EditVM> load(WidgetTester tester, Map<String, dynamic> json) async {
      await tester.pumpWidget(ProviderScope(
        child: Consumer(builder: (_, r, __) {
          ref = r;
          return const SizedBox();
        }),
      ));
      final vm = EditVM()
        ..unumdorlikValue = 3
        ..originalPlantationModel = EditPlantationModel.fromJson(json)
        ..plantationModel = EditPlantationModel.fromJson(json);
      vm.loadSubAreasForTest();
      return vm;
    }

    testWidgets('полигон не менялся — ключа нет', (tester) async {
      final vm = await load(tester, {
        "id": 1,
        "empty_area": 0.1,
        "empty_area_polygons": [tri],
      });
      vm.emptyArea.text = '0,1';
      final body = vm.buildPatchBodyForTest(ref);
      expect(body.containsKey("empty_area_polygons"), isFalse);
      expect(body.containsKey("not_usable_area_polygons"), isFalse);
    });

    testWidgets('нарисовали новый — список из одного', (tester) async {
      final vm = await load(tester, {"id": 1});
      vm.emptyAreaPolygon = [
        for (final c in tri) Coordinate.fromJson(Map<String, dynamic>.from(c))
      ];
      final body = vm.buildPatchBodyForTest(ref);
      expect(body["empty_area_polygons"], [tri]);
    });

    testWidgets('«Öçiriş» — пустой список', (tester) async {
      final vm = await load(tester, {
        "id": 1,
        "not_usable_area": 0.1,
        "not_usable_area_polygons": [tri],
      });
      vm.notUsableAreaPolygon = null;
      final body = vm.buildPatchBodyForTest(ref);
      expect(body["not_usable_area_polygons"], isEmpty);
    });

    testWidgets('на сервере два полигона — второй не теряется, правка закрыта',
        (tester) async {
      const tri2 = [
        {"latitude": 41.002, "longitude": 69.0},
        {"latitude": 41.002, "longitude": 69.001},
        {"latitude": 41.003, "longitude": 69.001},
      ];
      final vm = await load(tester, {
        "id": 1,
        "empty_area": 0.2,
        "empty_area_polygons": [tri, tri2],
        "coordinates": [
          {"latitude": 40.999, "longitude": 68.999},
          {"latitude": 40.999, "longitude": 69.002},
          {"latitude": 41.004, "longitude": 69.002},
          {"latitude": 41.004, "longitude": 68.999},
        ],
      });
      expect(vm.subAreaLocked(SubAreaKind.empty), isTrue);
      expect(vm.subAreaLocked(SubAreaKind.notUsable), isFalse);
      vm.emptyArea.text = '0,2';
      expect(vm.buildPatchBodyForTest(ref).containsKey("empty_area_polygons"),
          isFalse);

      // Зона мевы на втором полигоне — пересечение видно до отправки.
      vm.selectedDetails.add(FruitArea(
        area: 0.01,
        iqtisodiysamarasiz: false,
        coordinates: [
          Coordinate(latitude: 41.0021, longitude: 69.0005),
          Coordinate(latitude: 41.0021, longitude: 69.0009),
          Coordinate(latitude: 41.0024, longitude: 69.0009),
        ],
      ));
      expect(vm.validateAllSubAreas(),
          ('fruit_areas', "Maydon boşqa maydon bilan kesişmoqda"));

      vm.emptyAreaPolygon = null;
      expect(vm.buildPatchBodyForTest(ref)["empty_area_polygons"], [tri2]);
    });

    testWidgets('закрыли шторку — её ошибка не висит, ошибка формы остаётся',
        (tester) async {
      final vm = await load(tester, {"id": 1});
      vm.subAreaFail('sheet_area', "Plantatsiya yonida çiziş mumkin");
      vm.resetFields(ref);
      expect(vm.errorFor('sheet_area'), isNull);
      vm.subAreaFail('empty_area', "Oçiq maydonni xaritada çizing");
      vm.resetFields(ref);
      expect(vm.errorFor('empty_area'), "Oçiq maydonni xaritada çizing");
    });

    testWidgets('число изменили без рисунка — ошибка; старое — нет',
        (tester) async {
      final vm = await load(tester, {"id": 1, "empty_area": 2.0});
      vm.emptyArea.text = '2';
      vm.notUsableArea.text = '0';
      expect(vm.validateSubAreasForTest(), isNull);
      vm.emptyArea.text = '3';
      expect(vm.validateSubAreasForTest(),
          ('empty_area', "Oçiq maydonni xaritada çizing"));
      vm.notUsableArea.text = '1';
      vm.emptyArea.text = '2';
      expect(vm.validateSubAreasForTest(),
          ('not_usable_area', "Yaroqsiz maydonni xaritada çizing"));
    });
  });

  test('GA-32 правка: когда фруктовой зоне нужен рисунок', () {
    final vm = EditVM()
      ..selectedDetails = [
        FruitArea(fruit: 1, area: 1.5, iqtisodiysamarasiz: false),
      ];
    // Новая зона — рисунок обязателен.
    expect(vm.fruitZoneNeedsPolygon(1.0), isTrue);
    // Старая зона, площадь не меняли — можно без рисунка.
    vm.editingDetailIndex = 0;
    expect(vm.fruitZoneNeedsPolygon(1.5), isFalse);
    // Площадь поменяли — нужен рисунок.
    expect(vm.fruitZoneNeedsPolygon(2.0), isTrue);
    // Нарисовали — требование выполнено.
    vm.sheetPolygon = [Coordinate(latitude: 41, longitude: 69)];
    expect(vm.fruitZoneNeedsPolygon(2.0), isFalse);
  });

  test('GA-32 правка: ключи ошибок участков с индексом → поля', () {
    expect(EditVM.formFieldKey('fruit_areas[1]'), 'fruit_areas');
    expect(EditVM.formFieldKey('empty_area_polygons[0]'), 'empty_area');
    expect(
        EditVM.formFieldKey('not_usable_area_polygons[0]'), 'not_usable_area');
    expect(EditVM.formFieldKey('trellises'), 'trellis');
    expect(EditVM.formFieldKey(null), isNull);
  });

  testWidgets('GA-32 правка: «Öçiriş» и iqtisodiy снимают полигон зоны',
      (tester) async {
    late WidgetRef ref;
    await tester.pumpWidget(ProviderScope(
      child: Consumer(builder: (_, r, __) {
        ref = r;
        return const SizedBox();
      }),
    ));
    final poly = [
      Coordinate(latitude: 41, longitude: 69),
      Coordinate(latitude: 41, longitude: 69.001),
      Coordinate(latitude: 41.001, longitude: 69.001),
    ];
    EditVM zoneInSheet() {
      final vm = EditVM()
        ..selectedDetails = [
          FruitArea(
              fruit: 1,
              variety: 3,
              area: 1.5,
              iqtisodiysamarasiz: false,
              coordinates: poly),
        ]
        ..editingDetailIndex = 0
        ..selectedFruit = FruitModel(id: 1, name: 'Olma')
        ..selectedFruitVariety =
            FruitVarietyModel(id: 3, name: 'Golden', fruit: 1);
      vm.setSelectedDate2(DateTime(2020, 3));
      vm.cultivatedArea.text = '1,5';
      vm.sxema1.text = '4';
      vm.sxema2.text = '2';
      return vm;
    }

    // «Öçiriş» в шторке и сохранение с той же площадью.
    ref.read(switchIqtisodiy.notifier).state = false;
    final cleared = zoneInSheet()..sheetPolygon = null;
    cleared.addSelectedDetail(ref);
    expect(cleared.selectedDetails.single.coordinates, isNull);

    // Нарисованную зону переключили в «iqtisodiy samarasiz».
    ref.read(switchIqtisodiy.notifier).state = true;
    final econ = zoneInSheet()..sheetPolygon = poly;
    econ.economicInefficientAreaController.text = '0,5';
    econ.addSelectedDetail(ref);
    expect(econ.selectedDetails.single.coordinates, isNull);
  });

  test('GA-32 правка: вложенные ключи и copyWith с полигоном', () {
    expect(EditVM.formFieldKey('fruit_areas[1][coordinates]'), 'fruit_areas');
    final zone = FruitArea(
        fruit: 1, coordinates: [Coordinate(latitude: 41, longitude: 69)]);
    expect(zone.copyWith(area: 2).coordinates, zone.coordinates);
  });
}
