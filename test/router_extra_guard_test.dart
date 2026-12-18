import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agro_employee_public/src/core/routes/router_config.dart';
import 'package:agro_employee_public/src/data/model/plantation/new_plantation_model.dart';
import 'package:agro_employee_public/src/core/setting/setup.dart' as setup;
import 'package:agro_employee_public/src/feature/google_map/contour_edit_request.dart';
import 'package:agro_employee_public/src/feature/google_map/sub_area_request.dart';

/// Маршруты, которые строят экран из extra, без него уводят на главную
/// (диплинк, восстановление стека), а с правильным extra — пропускают.
void main() {
  testWidgets('extra-guard маршрутов', (tester) async {
    setup.accessToken = 'token';
    late BuildContext ctx;
    await tester.pumpWidget(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }));
    final config = RouterConfigService.router.configuration;

    Future<String> resolve(String path, Object? extra) async {
      final ml = await config.redirect(
        ctx,
        config.findMatch(Uri.parse(path), extra: extra),
        redirectHistory: [],
      );
      return ml.uri.path;
    }

    const map = '/plantationMapView';
    expect(await resolve(map, null), '/');
    expect(await resolve(map, 5), map);
    expect(await resolve(map, (5, <String, dynamic>{})), map);

    // Рисование — режим страницы «Yaqin plantatsiyalar», без extra.
    const nearby = '/nearbyPlantations';
    expect(await resolve(nearby, null), nearby);

    // Рисование участка (GA-32) — только с запросом участка.
    const subArea = '/subAreaDraw';
    expect(await resolve(subArea, null), '/');
    expect(await resolve(subArea, 7), '/');
    expect(
        await resolve(
            subArea,
            const SubAreaRequest(
              kind: SubAreaKind.empty,
              title: 'Oçiq maydon',
              contour: [],
              others: [],
              otherAreasHa: 0,
              contourHa: 0,
            )),
        subArea);

    // Перерисовка контура при правке — только с запросом.
    const contour = '/contourEdit';
    expect(await resolve(contour, null), '/');
    expect(await resolve(contour, 7), '/');
    expect(
        await resolve(contour,
            const ContourEditRequest(plantationId: 7, contour: [])),
        contour);

    // Форма после контура и выбора фермера.
    const detail = '/nearbyPlantations/detailPage';
    expect(await resolve(detail, null), '/');
    expect(await resolve(detail, 7), '/');
    expect(await resolve(detail, <String, dynamic>{}), '/');
    expect(await resolve(detail, <String, dynamic>{'farmerId': 7}), '/');
    expect(
        await resolve(detail,
            <String, dynamic>{'farmerId': 7, 'coordinates': <Coordinate>[]}),
        detail);
  });
}
