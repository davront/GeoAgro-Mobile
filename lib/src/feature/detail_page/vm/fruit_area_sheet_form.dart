import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/utils/date_utils.dart' show plantedDateFromApi;
import '../../../data/model/fruits/fruit_model.dart';
import '../../../data/model/fruits/fruit_rootstocks_model.dart';
import '../../../data/model/fruits/fruit_verity_modell.dart';
import '../../../data/model/plantation/new_plantation_model.dart'
    show Coordinate, FruitAreaFields;
import '../../edit/vm/edit_input_rules.dart' show sameRefName, splitSchema;
import 'fruit_catalog_form.dart';
import 'sub_area_form.dart';

/// Шторка мевали майдона в create и edit: поля, заполнение для правки,
/// сброс, «Qöşiş/Saqlaş» (новая — в конец, правка — на место).
/// Модели мевы у create и edit разные (и payload разный), поэтому строку
/// из полей собирает VM — [fruitAreaFromSheet].
mixin FruitAreaSheetForm<T extends FruitAreaFields>
    on ChangeNotifier, SubAreaForm, FruitCatalogForm {
  /// Свитчи шторки: в create — поля VM, в edit — глобальные провайдеры.
  StateProvider<bool> get sheetIqtisodiySwitch;
  StateProvider<bool> get sheetFencedSwitch;

  /// Снять все ошибки шторки (`sheet_*`).
  void clearSheetErrors();

  /// Снять ошибку списка мев после «Qöşiş/Saqlaş». create снимает
  /// `fruit`, edit — общую ошибку формы.
  void clearDetailsError();

  /// Строка мевы из полей шторки ([iqtisodiy] — экономически
  /// неэффективная зона: без даты, схемы и полигона).
  T fruitAreaFromSheet(WidgetRef ref, bool iqtisodiy);

  List<T> selectedDetails = [];

  /// Индекс мевы, которая правится в шторке; null — добавление новой.
  int? editingDetailIndex;
  bool get isEditingDetail => editingDetailIndex != null;

  final cultivatedArea = TextEditingController();
  final sxema1 = TextEditingController();
  final sxema2 = TextEditingController();
  final tonnaController = TextEditingController();
  final economicInefficientAreaController = TextEditingController();

  /// Ekilgan sana.
  DateTime? selectedDate2;

  @override
  List<(double, List<Coordinate>?)> get subAreaZones => [
        for (final d in selectedDetails)
          (
            d.iqtisodiysamarasiz == true
                ? d.economicInefficientArea ?? 0
                : d.area ?? 0,
            d.coordinates,
          ),
      ];

  @override
  int? get subAreaEditingIndex => editingDetailIndex;

  void setFruit(FruitModel? fruit) {
    selectedFruit = fruit;
    subAreaClearError('sheet_fruit');
    notifyListeners();
  }

  void setFruitVariety(FruitVarietyModel? fruitVariety) {
    selectedFruitVariety = fruitVariety;
    subAreaClearError('sheet_variety');
    notifyListeners();
  }

  void setFruitRoot(FruitRootstocksModel? fruitRoot) {
    selectedFruitRoot = fruitRoot;
    notifyListeners();
  }

  void setSelectedDate2(DateTime date) {
    selectedDate2 = date;
    subAreaClearError('sheet_date');
    notifyListeners();
  }

  void clearSelectedDate2() {
    selectedDate2 = null;
    notifyListeners();
  }

  /// Вставка новой мевы. create переопределяет: сдвигает слоты фото.
  void insertDetail(int index, T fa) {
    selectedDetails.insert(index, fa);
    notifyListeners();
  }

  /// Новая мева — в конец списка, правка — на место (фото слота остаётся).
  void putDetail(T fa) {
    final i = editingDetailIndex;
    if (i == null || i >= selectedDetails.length) {
      insertDetail(selectedDetails.length, fa);
    } else {
      selectedDetails[i] = fa;
    }
    clearDetailsError();
    notifyListeners();
  }

  /// «Qöşiş/Saqlaş» в шторке: проверку полей шторка делает до вызова.
  void addSelectedDetail(WidgetRef ref) {
    if (selectedFruit == null || selectedFruitVariety == null) return;
    final iqtisodiy = ref.read(sheetIqtisodiySwitch);
    if (!iqtisodiy &&
        (selectedDate2 == null ||
            cultivatedArea.text.isEmpty ||
            sxema1.text.isEmpty ||
            sxema2.text.isEmpty)) {
      return;
    }
    putDetail(fruitAreaFromSheet(ref, iqtisodiy));
    resetFields(ref);
  }

  /// Заполняет шторку мевой [index] для правки. Сначала справочник мев,
  /// потом мева/сорт/подвой по id, а без id — по имени (бэк присылает
  /// имена). Закрыли шторку или выбрали другую меву, пока грузилось, —
  /// результат не подставляем.
  Future<void> prefillDetail(int index, WidgetRef ref) async {
    if (index < 0 || index >= selectedDetails.length) return;
    final fa = selectedDetails[index];
    _resetSheet();
    editingDetailIndex = index;
    resetSheetSubArea(fa.coordinates);
    final iqtisodiy = fa.iqtisodiysamarasiz == true;
    ref.read(sheetIqtisodiySwitch.notifier).state = iqtisodiy;
    ref.read(sheetFencedSwitch.notifier).state =
        !iqtisodiy && fa.fenced == true;
    if (iqtisodiy) {
      economicInefficientAreaController.text =
          _fieldNum(fa.economicInefficientArea);
    } else {
      selectedDate2 = plantedDateFromApi(
          fa.plantedDate,
          switch (fa.plantedYear) {
            final int y => y,
            final String s => int.tryParse(s),
            _ => null,
          });
      cultivatedArea.text = _fieldNum(fa.area);
      tonnaController.text = _fieldNum(fa.weight);
      final parts = splitSchema(fa.schema);
      if (parts != null) {
        sxema1.text = parts.$1;
        sxema2.text = parts.$2;
      }
    }
    notifyListeners();

    // Шторку закрыли (resetFields) или строку размонтировали.
    bool stale() => editingDetailIndex != index || !ref.context.mounted;

    if (fruitList.isEmpty) await getFruit();
    if (stale()) return;
    final fruit =
        _match(fruitList, fa.fruit, fa.fruitName, (f) => f.id, (f) => f.name);
    if (fruit == null) return;
    selectedFruit = fruit;
    await loadFruitDetails(fruit);
    if (stale() || selectedFruit != fruit) return;
    selectedFruitVariety = _match(fruitVerityList, fa.variety, fa.varietyName,
        (v) => v.id, (v) => v.name);
    selectedFruitRoot = _match(fruitRootList, fa.rootstock, fa.rootstockName,
        (r) => r.id, (r) => r.name);
    notifyListeners();
  }

  /// Чистая шторка; любое закрытие и «Qöşiş/Saqlaş» её сбрасывают.
  void resetFields(WidgetRef ref) {
    _resetSheet();
    // Кнопку/строку могли размонтировать, пока была открыта шторка.
    if (!ref.context.mounted) return;
    ref.read(sheetIqtisodiySwitch.notifier).state = false;
    ref.read(sheetFencedSwitch.notifier).state = false;
  }

  void _resetSheet() {
    editingDetailIndex = null;
    resetSheetSubArea(null);
    // Ошибки шторки не переезжают в шторку другой зоны.
    clearSheetErrors();
    selectedFruit = null;
    selectedFruitVariety = null;
    selectedFruitRoot = null;
    selectedDate2 = null;
    cultivatedArea.clear();
    sxema1.clear();
    sxema2.clear();
    tonnaController.clear();
    economicInefficientAreaController.clear();
    notifyListeners();
  }

  static E? _match<E>(List<E> items, int? id, String? name,
          int? Function(E) idOf, String? Function(E) nameOf) =>
      items.where((e) => id != null && idOf(e) == id).firstOrNull ??
      items.where((e) => sameRefName(nameOf(e), name)).firstOrNull;

  /// Число в поле — с запятой, как его показывает decimalFormatter;
  /// 3.0 → «3», пусто → пустое поле.
  static String _fieldNum(num? v) {
    if (v == null) return '';
    final s = v == v.truncateToDouble() ? v.toInt().toString() : '$v';
    return s.replaceAll('.', ',');
  }
}
