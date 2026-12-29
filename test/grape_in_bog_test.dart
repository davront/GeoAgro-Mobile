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

  test('в остальных типах список целиком', () {
    expect(fruitsForType(fruits, 2), fruits);
    expect(fruitsForType(fruits, 3), fruits);
    expect(fruitsForType(fruits, null), fruits);
  });

  test('виноград в «Boğ» — ошибка, просит выбрать «Uzumzor»', () {
    expect(grapeInBogProblem(1, ['Olma', ' uzum ']), contains('Uzumzor'));
  });

  test('без винограда или не в «Boğ» — ошибки нет', () {
    expect(grapeInBogProblem(1, ['Olma', null]), isNull);
    expect(grapeInBogProblem(2, ['Uzum']), isNull);
  });
}
