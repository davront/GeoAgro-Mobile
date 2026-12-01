import 'package:agro_employee_public/src/data/model/plantation/edit_plantation.dart';
import 'package:agro_employee_public/src/feature/edit/vm/edit_vm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('выключенные свитчи и очищенное поле уходят в PATCH',
      (tester) async {
    late WidgetRef ref;
    await tester.pumpWidget(ProviderScope(
      child: Consumer(builder: (_, r, __) {
        ref = r;
        return const SizedBox();
      }),
    ));

    final json = {
      "id": 1,
      "empty_area": 2.5,
      "fertility_score": 3,
      "trellises": [
        {"trellis_type": 2, "trellis_installed_area": 1.0, "trellis_count": 5}
      ],
      "subsidies": [
        {"year": 2023, "contract_number": "A1", "direction": 1, "amount": 10}
      ],
    };
    final vm = EditVM()
      ..unumdorlikValue = 3
      ..originalPlantationModel = EditPlantationModel.fromJson(json)
      ..plantationModel = EditPlantationModel.fromJson(json)
      ..selectedEditSubsidy = EditPlantationModel.fromJson(json).subsidies!;
    vm.emptyArea.clear();
    ref.read(switchTrellis.notifier).state = false;
    ref.read(switchSubsidiya.notifier).state = false;

    final body = vm.buildPatchBodyForTest(ref);
    expect(body["trellises"], isEmpty);
    expect(body.containsKey("trellises"), isTrue);
    expect(body["subsidies"], isEmpty);
    expect(body["empty_area"], 0.0);
  });
}
