import 'dart:async';

import 'package:agro_employee_public/src/data/model/fruits/fruit_model.dart';
import 'package:agro_employee_public/src/data/repository/app_repository_impl.dart';
import 'package:agro_employee_public/src/feature/detail_page/vm/fruit_catalog_form.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Фейк репозитория: отвечает из словарей; сорт мевы 1 можно держать gate'ом.
class _FakeRepo implements AppRepositoryImpl {
  _FakeRepo({
    this.fruitsJson,
    this.verityByFruit = const {},
    this.rootByFruit = const {},
    this.verityGate,
  });

  final String? fruitsJson;
  final Map<String, String?> verityByFruit;
  final Map<String, String?> rootByFruit;
  final Completer<String?>? verityGate;

  @override
  Future<String?> getFruits() async => fruitsJson;

  @override
  Future<String?> getFruitsVerity({required String verity}) async {
    if (verity == '1' && verityGate != null) return verityGate!.future;
    return verityByFruit[verity];
  }

  @override
  Future<String?> getFruitsRootstocks({required String rootstocks}) async =>
      rootByFruit[rootstocks];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Host extends ChangeNotifier with FruitCatalogForm {
  _Host(this.fruitRepository);

  @override
  final AppRepositoryImpl fruitRepository;

  List<FruitModel> _fruits = [];
  @override
  List<FruitModel> get fruitList => _fruits;
  @override
  set fruitList(List<FruitModel> value) => _fruits = value;

  bool listLoading = false;
  bool detailsLoading = false;
  final errors = <String>[];

  @override
  void setFruitListLoading(bool value) => listLoading = value;
  @override
  void setFruitDetailsLoading(bool value) => detailsLoading = value;
  @override
  void logFruitError(String where, Object error) => errors.add(where);
}

final _olma = FruitModel(id: 1, name: 'Olma');

void main() {
  test('loadFruitDetails кладёт сорта и подвои выбранной мевы', () async {
    final repo = _FakeRepo(
      verityByFruit: {'1': '[{"id":10,"name":"Antonovka","fruit":1}]'},
      rootByFruit: {'Olma': '[{"id":20,"name":"M9","fruit":1}]'},
    );
    final host = _Host(repo)..selectedFruit = _olma;

    await host.loadFruitDetails(_olma);

    expect(host.fruitVerityList.single.name, 'Antonovka');
    expect(host.fruitRootList.single.id, 20);
    expect(host.varietyLoadError, isNull);
    expect(host.detailsLoading, isFalse);
  });

  test('пустой ответ сортов даёт текст «навы не найдены», null — общую ошибку',
      () async {
    final empty = _Host(_FakeRepo(verityByFruit: {'1': '[]'}))
      ..selectedFruit = _olma;
    await empty.loadFruitDetails(_olma);
    expect(empty.varietyLoadError, 'Bu meva uçun navlar topilmadi');

    final none = _Host(_FakeRepo())..selectedFruit = _olma;
    await none.loadFruitDetails(_olma);
    expect(none.varietyLoadError, isNotNull);
    expect(none.varietyLoadError, isNot(empty.varietyLoadError));
  });

  test('ответ для устаревшей мевы не подставляется', () async {
    final gate = Completer<String?>();
    final repo = _FakeRepo(verityGate: gate);
    final host = _Host(repo)..selectedFruit = _olma;

    final pending = host.loadFruitDetails(_olma);
    // Пока грузились сорта Olma, выбрали другую мевы.
    host.selectedFruit = FruitModel(id: 2, name: 'Nok');
    gate.complete('[{"id":10,"name":"Antonovka","fruit":1}]');
    await pending;

    expect(host.fruitVerityList, isEmpty);
  });

  test('getFruit: пустой справочник даёт ошибку загрузки', () async {
    final ok = _Host(_FakeRepo(fruitsJson: '[{"id":1,"name":"Olma"}]'));
    await ok.getFruit();
    expect(ok.fruitList.single.name, 'Olma');
    expect(ok.fruitLoadError, isNull);
    expect(ok.listLoading, isFalse);

    final empty = _Host(_FakeRepo());
    await empty.getFruit();
    expect(empty.fruitLoadError, isNotNull);
  });
}
