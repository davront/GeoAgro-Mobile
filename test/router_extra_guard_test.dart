import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agro_employee_public/src/core/routes/router_config.dart';
import 'package:agro_employee_public/src/data/model/plantation/new_plantation_model.dart';
import 'package:agro_employee_public/src/core/setting/setup.dart' as setup;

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

    const create = '/farmers/googleMaps';
    expect(await resolve(create, null), '/');
    expect(await resolve(create, 7), create);

    // Redirect родителя googleMaps не должен отбивать Map-extra детали.
    const detail = '/farmers/googleMaps/detailPage';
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
