import 'package:agro_employee_public/src/data/model/plantation/edit_plantation.dart';
import 'package:agro_employee_public/src/data/model/plantation/nearby_plantation_model.dart';
import 'package:agro_employee_public/src/feature/edit/vm/edit_vm.dart';
import 'package:agro_employee_public/src/feature/google_map/vm/create_map_page_vm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

const _square = [
  LatLng(41.0, 69.0),
  LatLng(41.0, 69.001),
  LatLng(41.001, 69.001),
  LatLng(41.001, 69.0),
];

void main() {
  group('карта: перерисовка контура при правке', () {
    test('начинается с текущего контура, выход без правок — без вопроса', () {
      final vm = CreateMapPageVm();
      addTearDown(vm.dispose);
      vm.configureContourEdit(plantationId: 7, contour: _square);
      expect(vm.drawingPoints, _square);
      expect(vm.hasUnsavedPoints, isFalse);
      expect(vm.initialCamera.target.latitude, closeTo(41.0005, 1e-9));
      vm.drawingPoints = [..._square.take(3)];
      expect(vm.hasUnsavedPoints, isTrue);
    });

    test('своя плантация — не сосед: не видна и не мешает', () {
      final vm = CreateMapPageVm();
      addTearDown(vm.dispose);
      vm.configureContourEdit(plantationId: 7, contour: _square);
      NearbyPlantation np(int id) => NearbyPlantation(
            id: id,
            status: 'approved',
            coordinates: [for (final p in _square) (p.latitude, p.longitude)],
          );
      vm.mergeNearby([np(7), np(8)], 300);
      expect(vm.userPlantations.map((p) => p.id), [8]);
    });
  });

  group('правка: новый контур уходит в PATCH', () {
    late WidgetRef ref;
    Future<EditVM> load(WidgetTester tester) async {
      await tester.pumpWidget(ProviderScope(
        child: Consumer(builder: (_, r, __) {
          ref = r;
          return const SizedBox();
        }),
      ));
      final json = {
        "id": 7,
        "chegara_area": 1.0,
        "coordinates": [
          for (final p in _square)
            {"latitude": p.latitude, "longitude": p.longitude}
        ],
      };
      return EditVM()
        ..unumdorlikValue = 3
        ..originalPlantationModel = EditPlantationModel.fromJson(json)
        ..plantationModel = EditPlantationModel.fromJson(json);
    }

    testWidgets('не перерисовывали — coordinates не шлём', (tester) async {
      final vm = await load(tester);
      expect(vm.buildPatchBodyForTest(ref).containsKey("coordinates"), isFalse);
      expect(vm.contourChanged, isFalse);
    });

    testWidgets('перерисовали — новый контур в теле и в проверке участков',
        (tester) async {
      final vm = await load(tester);
      final bigger = [
        const LatLng(41.0, 69.0),
        const LatLng(41.0, 69.002),
        const LatLng(41.002, 69.002),
        const LatLng(41.002, 69.0),
      ];
      vm.applyContour(bigger);
      expect(vm.contourChanged, isTrue);
      final sent = vm.buildPatchBodyForTest(ref)["coordinates"] as List;
      expect(sent.length, 4);
      expect(sent[2], {"latitude": 41.002, "longitude": 69.002});
      expect(vm.subAreaContour.length, 4);
      expect(vm.subAreaContour[1].longitude, 69.002);

      vm.resetContour();
      expect(vm.contourChanged, isFalse);
      expect(vm.buildPatchBodyForTest(ref).containsKey("coordinates"), isFalse);
    });
  });
}
