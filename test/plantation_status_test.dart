import 'package:flutter_test/flutter_test.dart';

import 'package:agro_employee_public/design_system/components/controls.dart'
    show AppStatus;
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/core/utils/plantation_status.dart';
import 'package:agro_employee_public/src/data/model/farmer/farmer_statistics_model.dart';
import 'package:agro_employee_public/src/data/model/plantation/edit_plantation.dart'
    show FruitArea;
import 'package:agro_employee_public/src/data/model/plantation/nearby_plantation_model.dart';
import 'package:agro_employee_public/src/feature/nearby/view/widgets/nearby_plantation_card.dart'
    show nearbyStatus;

void main() {
  test('plantationStatus: удаление > отказ > одобрено > на модерации', () {
    const deleting = (AppStrings.deletionRequested, AppStatus.rejected);
    const rejected = (AppStrings.rejected, AppStatus.rejected);
    const approved = (AppStrings.approved, AppStatus.approved);
    const pending = (AppStrings.pending, AppStatus.pending);
    // (isDeleting, isRejected, isChecked) → ожидаемый статус
    final table = {
      (false, false, false): pending,
      (false, false, true): approved,
      (false, true, false): rejected,
      (false, true, true): rejected,
      (true, false, false): deleting,
      (true, false, true): deleting,
      (true, true, false): deleting,
      (true, true, true): deleting,
    };
    for (final MapEntry(key: (d, r, c), :value) in table.entries) {
      expect(
        plantationStatus(isDeleting: d, isRejected: r, isChecked: c),
        value,
        reason: 'deleting=$d rejected=$r checked=$c',
      );
    }
  });

  test('nearbyStatus: неизвестный или пустой status → на модерации', () {
    const pending = (AppStrings.pending, AppStatus.pending);
    expect(nearbyStatus('archived'), pending);
    expect(nearbyStatus(''), pending);
    expect(
        nearbyStatus(
            NearbyPlantation.fromJson({'id': 1, 'status': null}).status),
        pending);
    expect(nearbyStatus(NearbyStatus.rejected).$2, AppStatus.rejected);
    expect(nearbyStatus(NearbyStatus.approved).$2, AppStatus.approved);
  });

  group('FruitArea.fromJson: ID не становится именем', () {
    test('число и строка-число → id, имя null', () {
      for (final raw in [5, "5"]) {
        final fa = FruitArea.fromJson({"fruit": raw});
        expect(fa.fruit, 5);
        expect(fa.fruitName, isNull);
        expect(fa.toJson()["fruit"], 5);
      }
    });

    test('строка-имя → имя, id null (дорезолвит правка)', () {
      final fa = FruitArea.fromJson({"fruit": "Olcha"});
      expect(fa.fruit, isNull);
      expect(fa.fruitName, "Olcha");
    });

    test('объект → id и имя; toJson отдаёт id', () {
      final fa = FruitArea.fromJson({
        "fruit": {"id": 5, "name": "Olma"},
        "variety": 7,
        "rootstock": "9",
      });
      expect((fa.fruit, fa.fruitName), (5, "Olma"));
      final back = FruitArea.fromJson(fa.toJson());
      expect((back.fruit, back.variety, back.rootstock), (5, 7, 9));
    });
  });

  test('FarmerData без INN: inn == null, ID не подставляется', () {
    final f = FarmerData.fromJson({"farmer_id": 42, "farmer_name": "Ali"});
    expect(f.id, 42);
    expect(f.inn, isNull);
  });
}
