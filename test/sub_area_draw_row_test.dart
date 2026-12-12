import 'dart:async';

import 'package:agro_employee_public/src/data/model/plantation/new_plantation_model.dart';
import 'package:agro_employee_public/src/feature/detail_page/view/widgets/sub_area_draw_row.dart';
import 'package:agro_employee_public/src/feature/detail_page/vm/detail_vm.dart';
import 'package:agro_employee_public/src/feature/google_map/sub_area_request.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DetailVM form() => DetailVM()
    ..coordinates = [
      Coordinate(latitude: 41, longitude: 69),
      Coordinate(latitude: 41, longitude: 69.0012),
      Coordinate(latitude: 41.0009, longitude: 69.0012),
      Coordinate(latitude: 41.0009, longitude: 69),
    ]
    ..polygonArea = 1.0
    ..emptyArea.text = '0,2';

  Future<BuildContext> ctx(WidgetTester tester) async {
    late BuildContext c;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (b) {
      c = b;
      return const SizedBox();
    })));
    return c;
  }

  testWidgets('вдали от плантации — ошибка у поля, а не тост под шторкой',
      (tester) async {
    final vm = form();
    addTearDown(vm.dispose);
    final context = await ctx(tester);
    await drawSubArea(context, vm, SubAreaKind.empty,
        gate: (_) async => "Plantatsiya yonida çiziş mumkin");
    expect(vm.errorFor('empty_area'), "Plantatsiya yonida çiziş mumkin");
    expect(vm.subAreaBusy, isFalse);
  });

  testWidgets('двойное нажатие во время проверки GPS — один запуск',
      (tester) async {
    final vm = form();
    addTearDown(vm.dispose);
    final context = await ctx(tester);
    final gps = Completer<String?>();
    var calls = 0;
    Future<String?> gate(List<(double, double)> _) {
      calls++;
      return gps.future;
    }

    final first = drawSubArea(context, vm, SubAreaKind.empty, gate: gate);
    expect(vm.subAreaBusy, isTrue);
    await drawSubArea(context, vm, SubAreaKind.empty, gate: gate);
    expect(calls, 1);
    gps.complete("Plantatsiya yonida çiziş mumkin");
    await first;
    expect(vm.subAreaBusy, isFalse);
  });
}
