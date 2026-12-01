import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import '../../vm/detail_vm.dart';
import 'fruit_bottom_shit_widget.dart.dart';
import 'form_style.dart';

/// Правка добавленного мевали майдона: шторка заполнена его данными,
/// «Saqlash» заменяет его на месте. Любое закрытие сбрасывает поля, чтобы
/// правка не попала в следующее «Meva maydoni qo'shish».
Future<void> editFruitArea(
    BuildContext context, WidgetRef ref, int index) async {
  // Двойной тап (строка и «Tahrirlaş») не открывает вторую шторку.
  if (_editOpen) return;
  _editOpen = true;
  try {
    final detailVm = ref.read(detailVM);
    unawaited(detailVm.prefillDetail(index, ref));
    await showFormSheet(
      context,
      (context) => const FruitBottomShitWidget(),
    );
    if (context.mounted) detailVm.resetFields(ref);
  } finally {
    _editOpen = false;
  }
}

bool _editOpen = false;

class FruitButton extends ConsumerStatefulWidget {
  const FruitButton({super.key});

  @override
  ConsumerState<FruitButton> createState() => _FruitButtonState();
}

class _FruitButtonState extends ConsumerState<FruitButton> {
  bool _isOpening = false;
  // Двойной тап не открывает вторую шторку поверх первой.
  bool _sheetOpen = false;

  Future<void> _open() async {
    if (_isOpening || _sheetOpen) return;
    final detailVm = ref.read(detailVM);
    // Справочник грузится один раз (с кешем на офлайн); пока грузится —
    // спиннер, чтобы кнопку не жали повторно.
    if (detailVm.fruitList.isEmpty) {
      setState(() => _isOpening = true);
      await detailVm.getFruit();
      if (!mounted) return;
      setState(() => _isOpening = false);
    }
    if (!mounted) return;
    if (detailVm.fruitList.isEmpty) {
      AppSnackBar.error(
        context,
        message: detailVm.fruitLoadError ?? "Mevalar röyxati yuklanmadi",
        actionLabel: "Qayta uriniş",
        onAction: _open,
      );
      return;
    }
    // Свайп/тап мимо шторки не стирает введённое: при повторном открытии
    // поля на месте. Очищают их только «Bekor qilish» и «Qo'shish».
    _sheetOpen = true;
    try {
      await showFormSheet(context, (context) => const FruitBottomShitWidget());
    } finally {
      _sheetOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FormAddRow(
      label: "Meva maydoni qöşiş",
      isLoading: _isOpening,
      onPressed: _open,
    );
  }
}
