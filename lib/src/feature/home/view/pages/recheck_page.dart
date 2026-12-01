import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../vm/status_plantations_vm.dart';
import 'status_plantations_page.dart';

final rejectedPageVM = ChangeNotifierProvider.autoDispose<StatusPlantationsVm>(
    (ref) => StatusPlantationsVm("rejected"));

class RecheckPage extends StatelessWidget {
  const RecheckPage({super.key});

  @override
  Widget build(BuildContext context) {
    return StatusPlantationsPage(
      title: "Rad etilgan",
      emptyMessage: "Rad etilgan plantatsiyalar yöq",
      provider: rejectedPageVM,
    );
  }
}
