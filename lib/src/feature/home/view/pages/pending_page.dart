import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../vm/status_plantations_vm.dart';
import 'status_plantations_page.dart';

final pendingPageVM = ChangeNotifierProvider.autoDispose<StatusPlantationsVm>(
    (ref) => StatusPlantationsVm("pending", newestFirst: true));

class PendingPage extends StatelessWidget {
  const PendingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return StatusPlantationsPage(
      title: "Körib çiqilmoqda",
      emptyMessage: "Körib çiqilayotgan plantatsiyalar yöq",
      provider: pendingPageVM,
    );
  }
}
