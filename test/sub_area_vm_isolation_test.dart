import 'package:agro_employee_public/src/feature/google_map/sub_area_request.dart';
import 'package:agro_employee_public/src/feature/google_map/view/pages/create_map_page.dart';
import 'package:agro_employee_public/src/feature/google_map/vm/create_map_page_vm.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

void main() {
  test('экран участка не трогает модель открытого под ним контура', () {
    const request = SubAreaRequest(
      kind: SubAreaKind.empty,
      title: 'Oçiq maydon',
      contour: [LatLng(41, 69), LatLng(41, 69.001), LatLng(41.001, 69.001)],
      others: [],
      otherAreasHa: 0,
      contourHa: 1,
      initial: [LatLng(41.0002, 69.0002)],
    );
    // Контур и участок берут модель каждый из своего провайдера.
    expect(CreateMapPage.vmProvider(null), same(mapPageVM));
    expect(CreateMapPage.vmProvider(request), isNot(same(mapPageVM)));

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final contourSub = container.listen(mapPageVM, (_, __) {});
    final subSub =
        container.listen(CreateMapPage.vmProvider(request), (_, __) {});
    final contourVm = contourSub.read();
    contourVm.drawingPoints = [const LatLng(41.1, 69.1)];

    subSub.read().configureSubArea(request);

    expect(contourVm.subArea, isNull);
    expect(contourVm.drawingPoints, [const LatLng(41.1, 69.1)]);
  });

  test('«Qayta çiziş» без изменений — выход без подтверждения', () {
    final vm = CreateMapPageVm();
    addTearDown(vm.dispose);
    vm.configureSubArea(const SubAreaRequest(
      kind: SubAreaKind.empty,
      title: 'Oçiq maydon',
      contour: [LatLng(41, 69), LatLng(41, 69.001), LatLng(41.001, 69.001)],
      others: [],
      otherAreasHa: 0,
      contourHa: 1,
      initial: [LatLng(41.0002, 69.0002), LatLng(41.0003, 69.0004)],
    ));
    expect(vm.hasUnsavedPoints, isFalse);
    vm.drawingPoints.add(const LatLng(41.0004, 69.0001));
    expect(vm.hasUnsavedPoints, isTrue);

    final contour = CreateMapPageVm();
    addTearDown(contour.dispose);
    expect(contour.hasUnsavedPoints, isFalse);
    contour.drawingPoints.add(const LatLng(41, 69));
    expect(contour.hasUnsavedPoints, isTrue);
  });

  const square = SubAreaRequest(
    kind: SubAreaKind.empty,
    title: 'Oçiq maydon',
    contour: [
      LatLng(41, 69),
      LatLng(41, 69.0012),
      LatLng(41.0009, 69.0012),
      LatLng(41.0009, 69),
    ],
    others: [],
    otherAreasHa: 0,
    contourHa: 1,
  );

  test('участок: «+» доступна без GPS, контур — только с GPS', () {
    final contour = CreateMapPageVm();
    addTearDown(contour.dispose);
    expect(contour.canAddPoint, isFalse);
    contour.currentLocation = const LatLng(41, 69);
    expect(contour.canAddPoint, isTrue);

    final sub = CreateMapPageVm();
    addTearDown(sub.dispose);
    sub.configureSubArea(square);
    expect(sub.canAddPoint, isTrue);
  });

  test('участок: перетащенная к углу контура вершина встаёт ровно в угол', () {
    final vm = CreateMapPageVm();
    addTearDown(vm.dispose);
    vm.configureSubArea(square);
    vm.drawingPoints = [const LatLng(41.0004, 69.0004)];
    vm.segmentDistances = [];
    vm.moveDrawingPoint(0, const LatLng(41.00001, 69.00001)); // ~1,3 м от угла
    expect(vm.drawingPoints.single, const LatLng(41, 69));
  });
}
