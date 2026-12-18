import 'package:flutter/widgets.dart';

/// Резервуары (бетонные и покрытые) в формах создания и правки: списки
/// контроллеров объёма, добавление и удаление. Основной контроллер каждого
/// вида всегда первый в списке; его удалить нельзя — на его место переходит
/// следующий.
mixin ReservoirForm on ChangeNotifier {
  /// Основные контроллеры: всегда первые в списках.
  TextEditingController get reservoirsBetonliVolume;
  TextEditingController get reservoirsQoplamaliVolume;

  // Списки для хранения нескольких резервуаров каждого типа
  final List<TextEditingController> reservoirsBetonliVolumes = [];
  final List<TextEditingController> reservoirsQoplamaliVolumes = [];

  // Инициализация: добавляем один контроллер по умолчанию
  void initializeReservoirs() {
    if (reservoirsBetonliVolumes.isEmpty) {
      reservoirsBetonliVolumes.add(reservoirsBetonliVolume);
    }
    if (reservoirsQoplamaliVolumes.isEmpty) {
      reservoirsQoplamaliVolumes.add(reservoirsQoplamaliVolume);
    }
  }

  // Методы для управления списками резервуаров
  void addBetonReservoir() {
    reservoirsBetonliVolumes.add(TextEditingController());
    notifyListeners();
  }

  void removeBetonReservoir(int index) {
    _removeReservoir(reservoirsBetonliVolumes, index, reservoirsBetonliVolume);
  }

  void addQoplamaliReservoir() {
    reservoirsQoplamaliVolumes.add(TextEditingController());
    notifyListeners();
  }

  void removeQoplamaliReservoir(int index) {
    _removeReservoir(
        reservoirsQoplamaliVolumes, index, reservoirsQoplamaliVolume);
  }

  /// Оставляет по одному пустому полю объёма каждого типа; остальные
  /// контроллеры освобождает.
  void resetReservoirs() {
    for (final c in [
      ...reservoirsBetonliVolumes,
      ...reservoirsQoplamaliVolumes
    ]) {
      if (c != reservoirsBetonliVolume && c != reservoirsQoplamaliVolume) {
        c.dispose();
      }
    }
    reservoirsBetonliVolumes
      ..clear()
      ..add(reservoirsBetonliVolume..clear());
    reservoirsQoplamaliVolumes
      ..clear()
      ..add(reservoirsQoplamaliVolume..clear());
    notifyListeners();
  }

  /// Всегда оставляем хотя бы один контроллер. Удаляемый основной
  /// контроллер заменяется вторым: его текст переезжает в основной.
  void _removeReservoir(
      List<TextEditingController> list, int index, TextEditingController main) {
    if (index >= 0 && index < list.length && list.length > 1) {
      final controller = list[index];
      if (controller == main) {
        final nextController = list[1];
        main.text = nextController.text;
        nextController.dispose();
        list.removeAt(1);
      } else {
        controller.dispose();
        list.removeAt(index);
      }
      notifyListeners();
    }
  }
}
