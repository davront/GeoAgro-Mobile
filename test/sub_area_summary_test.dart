import 'package:agro_employee_public/design_system/theme/app_theme.dart';
import 'package:agro_employee_public/src/feature/google_map/sub_area_request.dart';
import 'package:agro_employee_public/src/feature/google_map/view/widgets/drawing_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

void main() {
  const request = SubAreaRequest(
    kind: SubAreaKind.empty,
    title: 'Oçiq maydon',
    contour: [LatLng(41, 69), LatLng(41, 69.001), LatLng(41.001, 69.001)],
    others: [],
    otherAreasHa: 1.5,
    contourHa: 2,
    enteredHa: 0.3,
  );

  Future<void> pump(WidgetTester tester, double? drawn) {
    // Телефон 360×780 dp, как в поле.
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(ScreenUtilInit(
      builder: (_, __) => MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SubAreaSummary(request: request, drawnHa: drawn),
        ),
      ),
    ));
  }

  testWidgets('в пределах: сколько свободно, без предупреждений',
      (tester) async {
    await pump(tester, 0.3);
    expect(find.text('Böş qoldi'), findsOneWidget);
    expect(find.text('Kiritilgandan köp'), findsNothing);
    expect(find.text('Plantatsiyadan oşib ketdi'), findsNothing);
  });

  testWidgets('нарисовано больше введённого и больше плантации',
      (tester) async {
    await pump(tester, 0.6);
    expect(find.text('Kiritilgandan köp'), findsOneWidget);
    expect(find.text('Plantatsiyadan oşib ketdi'), findsOneWidget);
    expect(find.text('Böş qoldi'), findsNothing);
  });

  testWidgets('точек меньше трёх — рисунка ещё нет', (tester) async {
    await pump(tester, null);
    expect(find.text('—'), findsOneWidget);
  });
}
