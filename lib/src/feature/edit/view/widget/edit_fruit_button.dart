import 'package:agro_employee_public/src/feature/edit/vm/edit_vm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../detail_page/view/widgets/form_style.dart';

class EditFruitButton extends ConsumerWidget {
  const EditFruitButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Мева ро'йхати юкланаётганда (секин интернетда сезиларли вақт)
    // тугма ҳеч нарса кўрсатмасди — create formadagi FruitButton bilan
    // bir xil muammo (fruit_button.dart).
    final vm = ref.watch(editVm);
    return FormAddRow(
      label: "Meva maydonini qöşiş",
      isLoading: vm.openingNewDetail,
      onPressed: () => vm.addDetail(ref, context),
    );
  }
}
