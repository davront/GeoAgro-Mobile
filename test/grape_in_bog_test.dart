import 'package:agro_employee_public/src/data/model/fruits/fruit_model.dart';
import 'package:agro_employee_public/src/feature/detail_page/vm/plantation_type_form.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fruits = [
    FruitModel(id: 1, name: 'Olma'),
    FruitModel(id: 2, name: 'Uzum'),
    FruitModel(id: 3, name: 'Gilos'),
  ];

  test('в «Boğ» винограда в списке мев нет', () {
    expect(fruitsForType(fruits, 1).map((f) => f.name), ['Olma', 'Gilos']);
  });

  test('в «Uzumzor» в списке только виноград', () {
    expect(fruitsForType(fruits, 2).map((f) => f.name), ['Uzum']);
  });

  test('в «Uzumzor» без винограда в справочнике — список целиком', () {
    final noGrape = [fruits[0], fruits[2]];
    expect(fruitsForType(noGrape, 2), noGrape);
  });

  test('в остальных типах список целиком', () {
    expect(fruitsForType(fruits, 3), fruits);
    expect(fruitsForType(fruits, null), fruits);
  });

  test('виноград в «Boğ» — ошибка, просит выбрать «Uzumzor»', () {
    expect(fruitTypeProblem(1, ['Olma', ' uzum ']), contains('Uzumzor'));
  });

  test('не виноград в «Uzumzor» — ошибка, просит выбрать «Boğ»', () {
    expect(fruitTypeProblem(2, ['Uzum', 'Olma']), contains('Boğ'));
  });

  test('подходящие мевы — ошибки нет', () {
    expect(fruitTypeProblem(1, ['Olma', null]), isNull);
    expect(fruitTypeProblem(2, ['Uzum', null]), isNull);
    expect(fruitTypeProblem(3, ['Uzum', 'Olma']), isNull);
  });
}
