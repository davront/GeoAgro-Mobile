import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../vm/status_plantations_vm.dart';
import 'status_plantations_page.dart';

final approvedPageVM = ChangeNotifierProvider.autoDispose<StatusPlantationsVm>(
    (ref) => StatusPlantationsVm("approved"));

class ApprovedPage extends StatelessWidget {
  const ApprovedPage({super.key});

  @override
  Widget build(BuildContext context) {
    return StatusPlantationsPage(
      title: "Tasdiqlangan",
      emptyMessage: "Tasdiqlangan plantatsiyalar yöq",
      provider: approvedPageVM,
    );
  }
}
