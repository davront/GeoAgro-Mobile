import 'package:agro_employee_public/src/data/model/fruits/fruit_model.dart';
import 'package:agro_employee_public/src/data/model/fruits/fruit_verity_modell.dart';
import 'package:agro_employee_public/src/data/model/plantation/new_plantation_model.dart';
import 'package:agro_employee_public/src/feature/detail_page/vm/detail_vm.dart';
import 'package:agro_employee_public/src/feature/edit/vm/edit_input_rules.dart'
    show normalizeKontur;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:agro_employee_public/src/feature/google_map/map_geometry.dart';
import 'package:agro_employee_public/src/feature/google_map/sub_area_request.dart';

// ~1 m по широте и долготе (на 41°).
const _mLat = 1 / 111320.0;
const _mLng = 1 / 84000.0;
LatLng _p(double x, double y) => LatLng(41 + y * _mLat, 69 + x * _mLng);
List<LatLng> _sq(double x0, double y0, double s) =>
    [_p(x0, y0), _p(x0 + s, y0), _p(x0 + s, y0 + s), _p(x0, y0 + s)];
List<Coordinate> _coords(List<LatLng> p) => [
      for (final q in p)
        Coordinate(latitude: q.latitude, longitude: q.longitude)
    ];

void main() {
  test('процент расхождения — с запятой', () {
    expect(DetailVM.formatPercent(17.34), '17,3');
  });

  test('ключи ошибок бэка → поля формы', () {
    expect(DetailVM.formFieldForApi(null), isNull);
    expect(DetailVM.formFieldForApi('deal_date'), 'deal');
    expect(DetailVM.formFieldForApi('kontur_number'), 'kontur');
    expect(DetailVM.formFieldForApi('garden_established_year'), 'date');
    expect(DetailVM.formFieldForApi('land_type'), 'land_type');
  });

  group('DetailVM', () {
    late DetailVM vm;
    setUp(() => vm = DetailVM());
    tearDown(() => vm.dispose());

    test('контур: регистр и дубли', () {
      expect(normalizeKontur(' 125a '), '125A');
      vm.konturInputController.text = '125a';
      vm.addKonturNumber();
      vm.konturInputController.text = '125A';
      vm.addKonturNumber();
      expect(vm.konturNumbers, ['125A']);
      expect(vm.errorFor('kontur'), isNotNull);
    });

    test('шторка субсидии: сумма > 0, номер без учёта регистра', () {
      vm.setSelectedDate3(DateTime(2020));
      vm.subsidiyaContract.text = 'ab-1';
      vm.subsidiyaAmount.text = '0';
      vm.setSubsidyType(1);
      expect(vm.validateSubsidySheet(), isNotNull);
      expect(vm.errorFor('sub_amount'), isNotNull);

      vm.subsidiyaAmount.text = '1 000';
      expect(vm.validateSubsidySheet(), isNull);

      vm.selectedSubsidy.add(Subsidy(contractNumber: 'AB-1 '));
      expect(vm.validateSubsidySheet(), isNotNull);
      expect(vm.errorFor('sub_contract'), isNotNull);

      // Год субсидии раньше года сада — ошибка ещё в шторке.
      vm.selectedSubsidy.clear();
      vm.setSelectedDate(DateTime(2021));
      expect(vm.validateSubsidySheet(), isNotNull);
      expect(vm.errorFor('sub_year'), isNotNull);
    });

    test('шторка мевы: ошибки у полей, схема > 0', () {
      expect(vm.validateFruitSheet(false), isNotNull);
      expect(vm.errorFor('sheet_fruit'), isNotNull);
      vm.setFruit(FruitModel(id: 1, name: 'Olma'));
      expect(vm.errorFor('sheet_fruit'), isNull);

      vm.setFruitVariety(FruitVarietyModel(id: 1, name: 'Golden', fruit: 1));
      vm.setSelectedDate2(DateTime(2020, 3));
      vm.cultivatedArea.text = '0,05';
      expect(vm.validateFruitSheet(false), isNotNull);
      expect(vm.errorFor('sheet_area'), isNotNull);

      vm.cultivatedArea.text = '1,5';
      vm.sxema1.text = '0';
      vm.sxema2.text = '2';
      expect(vm.validateFruitSheet(false), isNotNull);
      expect(vm.errorFor('sheet_sxema1'), isNotNull);

      vm.sxema1.text = '4.';
      // GA-32: рисунок по желанию — зона добавляется и без него.
      expect(vm.validateFruitSheet(false), isNull);
      vm.sheetPolygon = _coords(_sq(10, 10, 30));
      expect(vm.validateFruitSheet(false), isNull);

      vm.setSelectedDate(DateTime(2021));
      expect(vm.validateFruitSheet(false), isNotNull);
      expect(vm.errorFor('sheet_date'), isNotNull);

      // Порядок = порядок полей: дата (выше) раньше схемы.
      vm.sxema1.text = '0';
      expect(vm.validateFruitSheet(false), isNotNull);
      expect(vm.errorFor('sheet_date'), isNotNull);
    });

    test('шторка мевы iqtisodiy: площадь (вверху) проверяется первой', () {
      expect(vm.validateFruitSheet(true), isNotNull);
      expect(vm.errorFor('sheet_econ'), isNotNull);
    });

    test('ошибки всех пустых полей видны сразу, скролл — к первой', () {
      expect(vm.validateFruitSheet(false), "Meva turini tanlang");
      expect(vm.erroredField, 'sheet_fruit');
      for (final f in ['sheet_date', 'sheet_area', 'sheet_sxema1']) {
        expect(vm.errorFor(f), isNotNull, reason: f);
      }
      expect(vm.errorCount('sheet_'), greaterThanOrEqualTo(4));
    });
  });

  test('ключи ошибок участков с индексом → поля формы', () {
    expect(DetailVM.formFieldForApi('fruit_areas[1]'), 'fruit');
    expect(DetailVM.formFieldForApi('empty_area_polygons[0]'), 'empty_area');
    expect(DetailVM.formFieldForApi('not_usable_area_polygons[0]'),
        'not_usable_area');
  });

  test('вложенные ключи участков тоже → поле', () {
    expect(DetailVM.formFieldForApi('fruit_areas[1][coordinates]'), 'fruit');
    expect(DetailVM.formFieldForApi('empty_area_polygons[0][2]'), 'empty_area');
  });

  group('GA-32 участки в форме создания', () {
    late DetailVM vm;
    setUp(() {
      vm = DetailVM()
        ..coordinates = _coords(_sq(0, 0, 100)) // ~1 га
        ..polygonArea = polygonAreaHa(_sq(0, 0, 100));
    });
    tearDown(() => vm.dispose());

    test('запрос: число не введено — ошибка у поля', () {
      expect(vm.subAreaRequest(SubAreaKind.empty), isNull);
      expect(vm.errorFor('empty_area'), "Avval maydonni kiriting");
    });

    test('запрос: сумма чисел больше контура — ошибка', () {
      vm.selectedDetails.add(FruitArea(area: 0.8, iqtisodiysamarasiz: false));
      vm.emptyArea.text = '0,5';
      expect(vm.subAreaRequest(SubAreaKind.empty), isNull);
      expect(vm.errorFor('empty_area'),
          "Maydonlar yiğindisi plantatsiya maydonidan katta");
    });

    test('запрос: нет контура — ошибка, не падение', () {
      vm.coordinates = [];
      vm.emptyArea.text = '0,2';
      expect(vm.subAreaRequest(SubAreaKind.empty), isNull);
      expect(vm.errorFor('empty_area'),
          "Plantatsiya çegarasi yöq — avval çegarani çizing");
    });

    test('запрос: остальные участки — текущие зоны и непригодная', () {
      vm.selectedDetails
        ..add(FruitArea(
            area: 0.1,
            iqtisodiysamarasiz: false,
            coordinates: _coords(_sq(10, 10, 30))))
        ..add(FruitArea(
            area: 0.1,
            iqtisodiysamarasiz: false,
            coordinates: _coords(_sq(50, 10, 30))));
      vm.removeDetailAt(1);
      vm.notUsableAreaPolygon = _coords(_sq(10, 60, 20));
      vm.emptyArea.text = '0,1';
      final r = vm.subAreaRequest(SubAreaKind.empty)!;
      expect(r.others.map((o) => o.$1),
          [SubAreaKind.fruit, SubAreaKind.notUsable]);
      expect(r.contour.length, 4);
    });

    test('рисунок заменяет число, поле снова свободно после «Öçiriş»', () {
      vm.emptyArea.text = '0,2';
      final points = _sq(10, 10, 30);
      vm.applySubArea(SubAreaKind.empty, points);
      expect(vm.hasSubArea(SubAreaKind.empty), isTrue);
      expect(double.parse(vm.emptyArea.text.replaceAll(',', '.')),
          closeTo(polygonAreaHa(points), 0.01));
      expect(vm.enteredHa(SubAreaKind.empty), 0.2);
      vm.clearSubArea(SubAreaKind.empty);
      expect(vm.hasSubArea(SubAreaKind.empty), isFalse);
    });

    test('«Kiritilgan» — число до первого рисунка, не прежний рисунок', () {
      vm.emptyArea.text = '0,2';
      vm.subAreaRequest(SubAreaKind.empty);
      vm.applySubArea(SubAreaKind.empty, _sq(10, 10, 30));
      // «Qayta çiziş»: в поле уже площадь рисунка.
      vm.subAreaRequest(SubAreaKind.empty);
      vm.applySubArea(SubAreaKind.empty, _sq(10, 10, 20));
      expect(vm.enteredHa(SubAreaKind.empty), 0.2);
    });

    test('экран рисования знает введённое число и сколько свободно', () {
      vm.emptyArea.text = '0,2';
      final r = vm.subAreaRequest(SubAreaKind.empty)!;
      expect(r.enteredHa, 0.2);
      expect(r.freeHa(0.3), closeTo(r.contourHa - r.otherAreasHa - 0.3, 1e-9));
      vm.applySubArea(SubAreaKind.empty, _sq(10, 10, 30));
      // «Qayta çiziş»: введённое — прежнее число, не площадь рисунка.
      expect(vm.subAreaRequest(SubAreaKind.empty)!.enteredHa, 0.2);
    });

    test('шторка другой зоны — «Kiritilgan» прежней не тянется', () {
      vm.cultivatedArea.text = '0,2';
      vm.applySubArea(SubAreaKind.fruit, _sq(10, 10, 30));
      vm.resetSheetSubArea(null);
      expect(vm.enteredHa(SubAreaKind.fruit), isNull);
      expect(vm.sheetPolygon, isNull);
    });

    test('точка контура без координат не превращается в (0,0)', () {
      vm.coordinates = [
        ...vm.coordinates,
        Coordinate(latitude: null, longitude: null),
      ];
      expect(vm.subAreaContourPairs.length, 4);
      expect(vm.subAreaContourPairs.any((p) => p.$1 == 0), isFalse);
    });

    test('сумма — по точной площади рисунков, не по округлённым числам', () {
      final contourHa = polygonAreaHa(_sq(0, 0, 100));
      vm.selectedDetails.add(FruitArea(
          area: 0.9,
          iqtisodiysamarasiz: false,
          coordinates: _coords(_sq(0, 0, 95))));
      vm.emptyArea.text =
          (contourHa - 0.901).toStringAsFixed(4).replaceAll('.', ',');
      expect(vm.subAreaRequest(SubAreaKind.empty), isNull);
      expect(vm.errorFor('empty_area'),
          "Maydonlar yiğindisi plantatsiya maydonidan katta");
    });

    test('перед отправкой: нарисованные участки пересекаются — ошибка', () {
      vm.selectedDetails.add(FruitArea(
          area: 0.09,
          iqtisodiysamarasiz: false,
          coordinates: _coords(_sq(10, 10, 30))));
      vm.emptyAreaPolygon = _coords(_sq(30, 30, 30));
      vm.emptyArea.text = '0,09';
      expect(vm.validateAllSubAreas(),
          ('fruit', "Maydon boşqa maydon bilan kesişmoqda"));
      vm.emptyAreaPolygon = _coords(_sq(50, 50, 30));
      expect(vm.validateAllSubAreas(), isNull);
    });

    test(
        'площадь контура с сервера чуть меньше расчётной — участок во весь контур проходит',
        () {
      // Правка: chegaraArea считает бэк, полигоны — клиент (≈0,1% разницы).
      vm.polygonArea = polygonAreaHa(_sq(0, 0, 100)) * 0.999;
      vm.emptyAreaPolygon = _coords(_sq(0, 0, 100));
      vm.emptyArea.text = '1';
      expect(vm.validateAllSubAreas(), isNull);
    });

    test('черновик: полигоны участков и зоны сохраняются', () {
      vm.emptyAreaPolygon = _coords(_sq(10, 10, 30));
      final draft = vm.subAreaDraft();
      final restored = DetailVM()..restoreSubAreaDraft(draft);
      addTearDown(restored.dispose);
      expect(restored.emptyAreaPolygon!.length, 4);
      expect(restored.notUsableAreaPolygon, isNull);

      // Черновик старой версии без ключей полигонов не стирает загруженные.
      final loaded = DetailVM()..emptyAreaPolygon = _coords(_sq(10, 10, 30));
      addTearDown(loaded.dispose);
      loaded.restoreSubAreaDraft({"v": 1});
      expect(loaded.emptyAreaPolygon, isNotNull);

      final zone =
          FruitArea(fruit: 1, area: 0.1, coordinates: _coords(_sq(10, 10, 30)));
      final back = DetailVM.fruitAreaFromDraft(DetailVM.fruitAreaToDraft(zone));
      expect(back.coordinates!.length, 4);
    });
  });

  testWidgets('GA-32: открытая и непригодная земля без рисунка — можно',
      (tester) async {
    final vm = DetailVM();
    addTearDown(vm.dispose);
    late WidgetRef ref;
    await tester.pumpWidget(ProviderScope(
      child: Consumer(builder: (_, r, __) {
        ref = r;
        return const SizedBox();
      }),
    ));
    vm.emptyArea.text = '2';
    vm.notUsableArea.text = '1';
    vm.validateFields(ref);
    expect(vm.errorFor('empty_area'), isNull);
    expect(vm.errorFor('not_usable_area'), isNull);
  });

  testWidgets('основная форма: все пустые поля подсвечены сразу',
      (tester) async {
    final vm = DetailVM();
    addTearDown(vm.dispose);
    late WidgetRef ref;
    await tester.pumpWidget(ProviderScope(
      child: Consumer(builder: (_, r, __) {
        ref = r;
        return const SizedBox();
      }),
    ));
    vm.validateFruitSheet(false);
    expect(vm.validateFields(ref), "Boğ barpo etilgan yilni tanlang");
    expect(vm.erroredField, 'date');
    for (final f in ['date', 'plantation_type', 'land_type', 'kontur']) {
      expect(vm.errorFor(f), isNotNull, reason: f);
    }
    // Новая проверка формы сбросила старые ошибки шторки.
    expect(vm.errorFor('sheet_fruit'), isNull);
  });
}
