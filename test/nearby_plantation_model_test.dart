import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:agro_employee_public/src/data/model/plantation/nearby_plantation_model.dart';

// Примеры ответов — из инструкции бэка по GA-33.
const _listJson = '''
{
  "count": 1248,
  "next": "https://host/api/plantations/nearby/?lat=39.11&lng=66.82&page=2",
  "previous": null,
  "results": [{
    "id": 866,
    "farmer_name": "Gʻulomov Aziz fermer xoʻjaligi",
    "district": {"id": 81, "name": "Kitob t"},
    "chegara_area": 2.03,
    "status": "approved",
    "fruits": ["Uzum", "Olma"],
    "center_lat": 39.1121,
    "center_lng": 66.8199,
    "distance": 0.0,
    "is_mine": false
  }, {
    "id": 900,
    "farmer_name": null,
    "district": null,
    "chegara_area": 0,
    "status": "pending",
    "fruits": [],
    "center_lat": null,
    "center_lng": null,
    "distance": null,
    "is_mine": true
  }]
}
''';

const _mapJson = '''
{
  "too_many": false,
  "results": [{
    "id": 866,
    "status": "approved",
    "center_lat": 39.1121,
    "center_lng": 66.8199,
    "distance": null,
    "coordinates": [[39.1128, 66.8194], [39.1119, 66.8188], [39.1115, 66.8203]]
  }]
}
''';

void main() {
  test('list response parses fields, null center and next page', () {
    final r = NearbyListResponse.fromJson(jsonDecode(_listJson));
    expect(r.count, 1248);
    expect(r.hasNext, isTrue);

    final first = r.results.first;
    expect(first.id, 866);
    expect(first.districtName, 'Kitob t');
    expect(first.chegaraArea, 2.03);
    expect(first.fruits, ['Uzum', 'Olma']);
    expect(first.distance, 0);
    expect(first.hasCenter, isTrue);
    expect(first.coordinates, isEmpty);

    final second = r.results[1];
    expect(second.farmerName, isNull);
    expect(second.districtId, isNull);
    expect(second.hasCenter, isFalse);
    expect(second.distance, isNull);
    expect(second.isMine, isTrue);
  });

  test('map response parses [[lat, lng]] contour', () {
    final r = NearbyMapResponse.fromJson(jsonDecode(_mapJson));
    expect(r.tooMany, isFalse);
    expect(r.results.single.coordinates,
        [(39.1128, 66.8194), (39.1119, 66.8188), (39.1115, 66.8203)]);
  });

  test('filter params: lists repeat, region dropped when districts set', () {
    expect(const NearbyFilter().toParams(), isEmpty);
    expect(const NearbyFilter(search: '  ').toParams(), isEmpty);

    final params = const NearbyFilter(
      search: " G'ulomov ",
      regionId: 7,
      districtIds: {81, 82},
      statuses: {NearbyStatus.approved},
      fruitIds: {3},
      mine: true,
    ).toParams();
    expect(params, {
      'search': "G'ulomov",
      'district_id': [81, 82],
      'status': ['approved'],
      'fruit': [3],
      'mine': 'true',
    });

    expect(const NearbyFilter(regionId: 7).toParams(), {'region_id': 7});
  });

  test('my district overrides region and districts, needs a known id', () {
    const f = NearbyFilter(
      regionId: 7,
      districtIds: {81, 82},
      myDistrict: true,
    );
    expect(f.hasFilters, isTrue);
    expect(f.toParams(myDistrictId: 16), {
      'district_id': [16],
    });
    // Район пользователя неизвестен — работают выбранные районы.
    expect(f.toParams(myDistrictId: 0), {
      'district_id': [81, 82],
    });
  });

  test('bounds limit: ~10 km passes, ~60 km is rejected', () {
    // 0.1° широты ≈ 11 км.
    expect(NearbyBounds.withinLimit(39.0, 66.0, 39.1, 66.1), isTrue);
    expect(NearbyBounds.withinLimit(39.0, 66.0, 39.55, 66.1), isFalse);
    expect(NearbyBounds.withinLimit(39.0, 66.0, 39.1, 66.8), isFalse);
  });

  test('districts list accepts bare array and paginated envelope', () {
    const item = {
      'id': 81,
      'name': 'Kitob t',
      'region': 7,
      'region_name': 'Qashqadaryo'
    };
    expect(DistrictOption.listFrom([item]).single.regionName, 'Qashqadaryo');
    expect(
        DistrictOption.listFrom({
          'results': [item]
        }).single.id,
        81);
    expect(DistrictOption.listFrom('oops'), isEmpty);
  });
}
