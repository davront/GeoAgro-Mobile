import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/core/storage/app_storage.dart';
import 'package:agro_employee_public/src/core/utils/plantation_location_guard.dart';

// Квадрат ~100×100 м у (41, 69).
const _contour = [
  (41.0, 69.0),
  (41.0009, 69.0),
  (41.0009, 69.0012),
  (41.0, 69.0012),
];

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await AppStorage.$writeDouble(key: StorageKey.limitKm, value: 1.0);
  });

  test('внутри контура — можно рисовать', () async {
    expect(
      await PlantationLocationGuard.checkCanDrawSubArea(_contour,
          userLoc: {"latitude": 41.0004, "longitude": 69.0006}),
      isNull,
    );
  });

  test('в 5 км при limit_km 1 — нельзя', () async {
    expect(
      await PlantationLocationGuard.checkCanDrawSubArea(_contour,
          userLoc: {"latitude": 41.045, "longitude": 69.0006}),
      "Plantatsiya yonida çiziş mumkin",
    );
  });

  test('нет GPS — текст про местоположение', () async {
    expect(
      await PlantationLocationGuard.checkCanDrawSubArea(_contour,
          userLoc: null, locate: false),
      AppStrings.taskLocationUnavailable,
    );
  });

  test('нет контура — сначала нарисовать границу', () async {
    expect(
      await PlantationLocationGuard.checkCanDrawSubArea(const [],
          userLoc: {"latitude": 41.0, "longitude": 69.0}),
      "Plantatsiya çegarasi yöq — avval çegarani çizing",
    );
  });
}
