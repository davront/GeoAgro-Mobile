import 'dart:io';

import 'package:agro_employee_public/src/data/model/plantation/edit_plantation.dart';
import 'package:agro_employee_public/src/feature/edit/vm/edit_input_rules.dart';
import 'package:agro_employee_public/src/feature/edit/vm/edit_vm.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Правка, валидная до проверки фото: сад 2020, одна мева, 2 фото на сервере
/// (минимум = 1 + 1 мева = 2).
EditVM _validEdit(WidgetRef ref, {List<Map<String, dynamic>>? fruits}) {
  final json = {
    "id": 1,
    "garden_established_year": 2020,
    "images": [
      {"id": 10, "image_url": "https://x/10.jpg"},
      {"id": 11, "image_url": "https://x/11.jpg"},
    ],
    "fruit_areas": fruits ??
        [
          {"fruit": 1, "variety": 2, "area": 1.0, "planted_year": 2021}
        ],
  };
  final model = EditPlantationModel.fromJson(json);
  final vm = EditVM()
    ..unumdorlikValue = 0
    ..originalPlantationModel = model
    ..plantationModel = EditPlantationModel.fromJson(json)
    ..selectedDetails = [...model.fruitAreas!]
    ..konturNumbers = ['1'];
  vm.applyImages(model, json);
  vm.setPlantationType(3);
  vm.setIssiqxonaType(1);
  vm.setYerTuri(2);
  vm.notUsableArea.text = '0';
  vm.emptyArea.text = '0';
  ref.read(switchInvestmentMahhalliy.notifier).state = true;
  vm.investmentMahhalliyAmount.text = '100';
  return vm;
}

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

// Общие правила create и edit формы плантации.
void main() {
  test('минимум фото', () {
    int min({
      int fruits = 0,
      bool lalmi = false,
      double empty = 0,
      bool drip = false,
      bool trellis = false,
      bool reservoir = false,
    }) =>
        minPhotosRequired(
            fruits: fruits,
            lalmi: lalmi,
            emptyArea: empty,
            drip: drip,
            trellis: trellis,
            reservoir: reservoir);
    expect(min(), 1);
    expect(min(fruits: 2), 3);
    expect(min(empty: 0.1), 2);
    expect(
        min(
            fruits: 2,
            lalmi: true,
            empty: 1,
            drip: true,
            trellis: true,
            reservoir: true),
        8);
  });

  test('площадь мевы: null-флаг — обычная', () {
    expect(fruitAreaOf(area: 2, economicInefficientArea: 5), 2);
    expect(
        fruitAreaOf(
            iqtisodiysamarasiz: false, area: 2, economicInefficientArea: 5),
        2);
    expect(
        fruitAreaOf(
            iqtisodiysamarasiz: true, area: 2, economicInefficientArea: 5),
        5);
    expect(fruitAreaOf(iqtisodiysamarasiz: true), 0);
  });

  test('контур', () {
    expect(normalizeKontur(' 125a '), '125A');
    expect(normalizeKontur('12-5/a'), '125A');
  });

  test('год раньше года сада', () {
    expect(yearBeforeGarden(2019, 2020), isTrue);
    expect(yearBeforeGarden(2020, 2020), isFalse);
    expect(yearBeforeGarden(null, 2020), isFalse);
    expect(yearBeforeGarden(2019, null), isFalse);
  });

  testWidgets('edit: минимум фото — оставшиеся серверные + новые',
      (tester) async {
    final ref = await _ref(tester);
    final vm = _validEdit(ref);
    expect(vm.validateFields(ref), isNull);

    vm.removeExistingImage(0);
    expect(vm.validateFields(ref), 'Kamida 2 ta rasm yuklang (1/2)');
    expect(vm.erroredField, 'images');

    vm.addLocalPhoto(File('a.jpg'));
    expect(vm.erroredField, isNull);
    expect(vm.validateFields(ref), isNull);

    // Замена серверного фото числа не меняет.
    vm.addLocalPhoto(File('b.jpg'), replaceIndex: 0);
    expect(vm.validateFields(ref), isNull);
  });

  testWidgets('edit: год посадки раньше сада, iqtisodiy не сверяем',
      (tester) async {
    final ref = await _ref(tester);
    expect(
        _validEdit(ref, fruits: [
          {"fruit": 1, "variety": 2, "area": 1.0, "planted_year": 2019}
        ]).validateFields(ref),
        contains("oldin bölişi mumkin emas"));
    expect(
        _validEdit(ref, fruits: [
          {
            "fruit": 1,
            "variety": 2,
            "planted_year": 2019,
            "iqtisodiy_samarasiz": true,
            "economic_inefficient_area": 1.0
          }
        ]).validateFields(ref),
        isNull);
  });

  testWidgets('edit: пустая fertility с сервера не уходит в PATCH',
      (tester) async {
    final ref = await _ref(tester);
    final vm = _validEdit(ref);
    expect(
        vm.buildPatchBodyForTest(ref).containsKey("fertility_score"), isFalse);
    vm.setUnumdorlikValue(0);
    expect(vm.buildPatchBodyForTest(ref)["fertility_score"], 1);
  });

  testWidgets('remote: сдвинутый год сада позже посадки — ошибка на годе',
      (tester) async {
    final ref = await _ref(tester);
    final vm = _validEdit(ref);
    expect(vm.validateRemoteFields(ref), isNull);
    vm.setSelectedDate(DateTime(2022));
    expect(vm.validateRemoteFields(ref), contains("(2021) keyin"));
    expect(vm.erroredField, 'garden_established_year');
  });
}
