import 'package:agro_employee_public/src/core/routes/app_route_names.dart';
import 'package:agro_employee_public/src/core/services/home_widget_service.dart';
import 'package:agro_employee_public/src/data/model/plantation/plantations_list_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  (String, Object?)? route(String uri) =>
      HomeWidgetService.routeFor(Uri.parse(uri));

  test('тап по виджету ведёт только на известные экраны', () {
    expect(route('geoagro://widget/rejected'),
        ('/${AppRouteNames.recheckPage}', null));
    expect(route('geoagro://widget/map'),
        ('/${AppRouteNames.nearbyPlantations}', null));
    expect(route('geoagro://widget/plantation?id=42'),
        ('/${AppRouteNames.plantationView}', 42));

    expect(route('geoagro://widget/home'), isNull);
    expect(route('geoagro://widget/plantation?id=-1'), isNull);
    expect(route('geoagro://widget/plantation?id=x'), isNull);
    expect(route('geoagro://widget/editPage'), isNull);
    expect(route('https://widget/rejected'), isNull);
    expect(route('geoagro://other/rejected'), isNull);
  });

  test('строки отклонённых: не больше трёх, без пустых частей', () {
    final rows = HomeWidgetService.rejectedRows([
      Result(id: 1, farmerName: 'Karimov A.', district: District(name: 'Qibray')),
      Result(id: 2, farmerName: ''),
      Result(),
      Result(id: 3),
      Result(id: 4),
    ]);
    expect(rows.map((r) => r['id']), [1, 2, 3]);
    expect(rows[0]['meta'], 'Karimov A. · Qibray');
    expect(rows[1]['meta'], '');
  });
}
