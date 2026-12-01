import 'package:agro_employee_public/src/data/model/fruits/fruit_model.dart';
import 'package:agro_employee_public/src/data/model/fruits/fruit_verity_modell.dart';
import 'package:agro_employee_public/src/data/model/plantation/new_plantation_model.dart';
import 'package:agro_employee_public/src/feature/detail_page/vm/detail_vm.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
      expect(DetailVM.normalizeKontur(' 125a '), '125A');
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
