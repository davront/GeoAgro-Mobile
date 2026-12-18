import 'package:flutter/foundation.dart';

import '../../../data/model/fruits/fruit_model.dart';
import '../../../data/model/fruits/fruit_rootstocks_model.dart';
import '../../../data/model/fruits/fruit_verity_modell.dart';
import '../../../data/repository/app_repository_impl.dart';

/// Справочники мев (мева, сорт, подвой) для шторки мевы в create и edit.
/// Списки мев создание держит в своём поле, edit — в общем [fruitList]
/// (его же читают другие экраны), поэтому список отдаётся через геттер.
mixin FruitCatalogForm on ChangeNotifier {
  AppRepositoryImpl get fruitRepository;

  List<FruitModel> get fruitList;
  set fruitList(List<FruitModel> value);

  /// Флаги загрузки и лог: у create и edit разные поля и формат записи.
  void setFruitListLoading(bool value);
  void setFruitDetailsLoading(bool value);
  void logFruitError(String where, Object error);

  List<FruitVarietyModel> fruitVerityList = [];
  List<FruitRootstocksModel> fruitRootList = [];
  FruitModel? selectedFruit;
  FruitVarietyModel? selectedFruitVariety;
  FruitRootstocksModel? selectedFruitRoot;

  /// Ошибки загрузки справочников — отдельно от ошибок сохранения.
  String? fruitLoadError;
  String? varietyLoadError;

  static const _noReference =
      "Röyxat yuklanmadi. Internetni tekşirib, qayta urinib köring";

  Future<void> getFruit() async {
    setFruitListLoading(true);
    fruitLoadError = null;
    notifyListeners();
    try {
      final data = await fruitRepository.getFruits();
      if (data != null) fruitList = fruitModelFromJson(data);
    } catch (e) {
      logFruitError('getFruit', e);
    } finally {
      if (fruitList.isEmpty) fruitLoadError = _noReference;
      setFruitListLoading(false);
      notifyListeners();
    }
  }

  /// Сорта и подвои выбранной мевы. Подвой необязателен — ошибка
  /// показывается только для сортов. Ответ для мевы, которую уже сменили,
  /// отбрасывается — иначе списки A перезаписали бы списки B.
  Future<void> loadFruitDetails(FruitModel fruit) async {
    fruitVerityList = [];
    fruitRootList = [];
    setFruitDetailsLoading(true);
    varietyLoadError = null;
    notifyListeners();
    List<FruitVarietyModel>? varieties;
    List<FruitRootstocksModel> roots = [];
    try {
      final results = await Future.wait([
        fruitRepository.getFruitsVerity(verity: fruit.id.toString()),
        fruitRepository.getFruitsRootstocks(rootstocks: fruit.name),
      ]);
      if (results[0] != null) {
        varieties = fruitVarietyModelFromJson(results[0]!);
      }
      if (results[1] != null) {
        roots = fruitRootstocksModelFromJson(results[1]!);
      }
    } catch (e) {
      logFruitError('loadFruitDetails', e);
    }
    // Пока грузилось, выбрали другую меву — ответ устарел (её загрузка
    // сама снимет спиннер). Меву сбросили — спиннер снимаем здесь.
    if (selectedFruit != fruit) {
      if (selectedFruit == null) {
        setFruitDetailsLoading(false);
        notifyListeners();
      }
      return;
    }
    fruitVerityList = varieties ?? [];
    fruitRootList = roots;
    if (varieties == null) {
      varietyLoadError = _noReference;
    } else if (varieties.isEmpty) {
      varietyLoadError = "Bu meva uçun navlar topilmadi";
    }
    setFruitDetailsLoading(false);
    notifyListeners();
  }
}
