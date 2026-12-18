import 'package:agro_employee_public/src/feature/detail_page/vm/plantation_type_form.dart';
import 'package:agro_employee_public/src/feature/edit/vm/edit_input_rules.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _Host extends ChangeNotifier with PlantationTypeForm {
  final cleared = <String>[];

  @override
  void clearTypeError(String field) => cleared.add(field);
}

void main() {
  test('смена типа на другой сбрасывает подтипы прежнего типа', () {
    final host = _Host()
      ..setPlantationType(1)
      ..setBogType(1)
      ..setBogSubtype(7)
      ..setIssiqxonaType(4);

    host.setPlantationType(2);

    expect(host.selectedBogType, isNull);
    expect(host.selectedBogSubtype, isNull);
    expect(host.selectedIssiqxonaType, isNull);
  });

  test('подтип сохраняется, пока тип бога остаётся интенсивным', () {
    final host = _Host()
      ..setPlantationType(1)
      ..setBogType(1)
      ..setBogSubtype(7);

    host.setBogType(1);
    expect(host.selectedBogSubtype, 7);

    host.setBogType(2);
    expect(host.selectedBogSubtype, isNull);
    expect(host.selectedBogType, 2);
  });

  test('узум держится при повторном выборе своего типа и сбрасывается при уходе',
      () {
    final host = _Host()
      ..setPlantationType(2)
      ..setUzumType(3)
      ..setPlantationType(2);
    expect(host.selectedUzumType, 3);

    host.setPlantationType(1);
    expect(host.selectedUzumType, isNull);
  });

  test('каждый сеттер снимает ошибку своего поля', () {
    final host = _Host();
    host.setPlantationType(3);
    expect(host.cleared, ['plantation_type', 'type_choice']);

    host.cleared.clear();
    host.setBogSubtype(1);
    host.setIssiqxonaType(2);
    expect(host.cleared, ['subtype', 'type_choice']);
  });

  test('restoreTypeSelections пишет без сброса зависимых полей', () {
    final host = _Host()
      ..restoreTypeSelections(
        plantationType: 1,
        bogType: 2,
        bogSubtype: 9,
        uzumType: 5,
        issiqxonaType: 6,
      );
    // Восстановление не чистит «лишние» подтипы — это дело сеттеров.
    expect(host.selectedBogSubtype, 9);
    expect(host.selectedUzumType, 5);
    expect(host.cleared, isEmpty);
  });

  test('обязательный подтип: первая ошибка по выбранному типу', () {
    (String, String)? problem({
      int? type,
      int? bog,
      int? subtype,
      int? uzum,
      int? issiq,
    }) =>
        typeChoiceProblem(
          plantationType: type,
          bogType: bog,
          bogSubtype: subtype,
          uzumType: uzum,
          issiqxonaType: issiq,
        );

    expect(problem(type: 1)?.$1, 'type_choice');
    expect(problem(type: 1, bog: 1)?.$1, 'subtype');
    expect(problem(type: 1, bog: 2), isNull);
    expect(problem(type: 2)?.$1, 'type_choice');
    expect(problem(type: 2, uzum: 1), isNull);
    expect(problem(type: 3)?.$1, 'type_choice');
    expect(problem(type: 3, issiq: 1), isNull);
    // Тип не выбран — проверяет экран; подтипы чужих типов не важны.
    expect(problem(), isNull);
    expect(problem(type: 2, bog: 1), isA<(String, String)>());
  });
}
