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

  testWidgets('GA-32: полигоны фруктовых зон не теряются при правке',
      (tester) async {
    late WidgetRef ref;
    await tester.pumpWidget(ProviderScope(
      child: Consumer(builder: (_, r, __) {
        ref = r;
        return const SizedBox();
      }),
    ));

    const square = [
      {"latitude": 41.0, "longitude": 69.0},
      {"latitude": 41.0, "longitude": 69.001},
      {"latitude": 41.001, "longitude": 69.001},
    ];
    final json = {
      "id": 1,
      "fruit_areas": [
        {"fruit": 1, "variety": 3, "area": 1.5, "coordinates": square},
        {"fruit": 2, "variety": 4, "area": 0.5},
      ],
    };
    final model = EditPlantationModel.fromJson(json);
    final vm = EditVM()
      ..unumdorlikValue = 3
      ..originalPlantationModel = model
      ..plantationModel = EditPlantationModel.fromJson(json)
      ..selectedDetails = [...model.fruitAreas!];
    final body = vm.buildPatchBodyForTest(ref);
    final fruits = body["fruit_areas"] as List;
    expect(fruits[0]["coordinates"], square);
    // Зона без полигона уходит без ключа — бэк оставляет её числом.
    expect((fruits[1] as Map).containsKey("coordinates"), isFalse);
  });
}
