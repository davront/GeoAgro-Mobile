import 'package:flutter/foundation.dart';

import '../../../data/model/fruits/fruit_model.dart';

/// Виноград в справочнике мев. ponytail: по имени — id «Uzum» в коде нет,
/// а у мевы с бэка нет вида плантации; появится флаг — сверять по нему.
bool isGrape(String? fruitName) => fruitName?.trim().toLowerCase() == 'uzum';

/// Мевы для шторки: в «Boğ» (1) винограда нет, в «Uzumzor» (2) — только он.
/// Винограда в справочнике нет — список целиком, иначе шторка пустая.
List<FruitModel> fruitsForType(List<FruitModel> all, int? plantationType) {
  if (plantationType == 1) return all.where((f) => !isGrape(f.name)).toList();
  final grapes = all.where((f) => isGrape(f.name)).toList();
  return plantationType == 2 && grapes.isNotEmpty ? grapes : all;
}

/// Мевы в зонах не подходят к типу (выбрали мевы, потом сменили тип).
String? fruitTypeProblem(int? plantationType, Iterable<String?> fruitNames) {
  if (plantationType == 1 && fruitNames.any(isGrape)) {
    return "Uzum — bu uzumzor, boğ emas. Plantatsiya turini «Uzumzor» qiling "
        "yoki uzum maydonini öçiring";
  }
  if (plantationType == 2 && fruitNames.any((n) => n != null && !isGrape(n))) {
    return "Uzumzorda faqat uzum böladi. Plantatsiya turini «Boğ» qiling "
        "yoki boşqa meva maydonlarini öçiring";
  }
  return null;
}

/// Тип плантации и его подтипы (бог, интенсив, узум, теплица) в формах
/// создания и правки. Выбор «лишнего» подтипа при смене типа сбрасывается:
/// иначе он уходит в payload невидимым, и бэк отвечает ошибкой.
mixin PlantationTypeForm on ChangeNotifier {
  /// Снимает ошибку поля [field] при смене выбора. create снимает по ключу,
  /// edit — общую ошибку формы.
  void clearTypeError(String field);

  int? _plantationType;
  int? get selectedPlantationType => _plantationType;

  int? _bogType;
  int? get selectedBogType => _bogType;

  int? _bogSubtype;
  int? get selectedBogSubtype => _bogSubtype;

  int? _uzumType;
  int? get selectedUzumType => _uzumType;

  int? _issiqxonaType;
  int? get selectedIssiqxonaType => _issiqxonaType;

  void setPlantationType(int? value) {
    _plantationType = value;
    clearTypeError('plantation_type');
    clearTypeError('type_choice');
    // Dropdown каждого подтипа виден только при своём типе — при смене
    // остальные сбрасываем.
    if (value != 1) {
      _bogType = null;
      _bogSubtype = null;
    }
    if (value != 2) {
      _uzumType = null;
    }
    if (value != 3) {
      _issiqxonaType = null;
    }
    notifyListeners();
  }

  void setBogType(int? value) {
    _bogType = value;
    clearTypeError('type_choice');
    // Subtype-дропдаун виден только при bogType == 1 (intensiv).
    if (value != 1) {
      _bogSubtype = null;
    }
    notifyListeners();
  }

  void setBogSubtype(int? value) {
    _bogSubtype = value;
    clearTypeError('subtype');
    notifyListeners();
  }

  void setUzumType(int? value) {
    _uzumType = value;
    clearTypeError('type_choice');
    notifyListeners();
  }

  void setIssiqxonaType(int? value) {
    _issiqxonaType = value;
    clearTypeError('type_choice');
    notifyListeners();
  }

  /// Прямая запись без сброса зависимых полей и без уведомления: для
  /// восстановления черновика и загрузки плантации.
  void restoreTypeSelections({
    required int? plantationType,
    required int? bogType,
    required int? bogSubtype,
    required int? uzumType,
    required int? issiqxonaType,
  }) {
    _plantationType = plantationType;
    _bogType = bogType;
    _bogSubtype = bogSubtype;
    _uzumType = uzumType;
    _issiqxonaType = issiqxonaType;
  }

  /// Подтипы без типа плантации: бог, подтип, узум, теплица — в null.
  void resetTypeChoices() {
    _bogType = null;
    _bogSubtype = null;
    _uzumType = null;
    _issiqxonaType = null;
  }
}
