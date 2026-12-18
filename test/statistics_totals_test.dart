import 'package:agro_employee_public/src/data/model/farmer/farmer_statistics_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('StatisticsTotals берёт итоги из /api/statistics/', () {
    final t = StatisticsTotals.fromJson({
      "plantations": {
        "total_plantations": 213,
        "approved_plantations": 194,
        "rejected_plantations": 0,
        "total_area": 642.56,
        "approved_area": 578.57,
      },
      "plantation_types": {"bogs_count": 167, "uzumzors_count": 46},
      "fruits": {"total_planted_area": 613.53},
    });
    expect(t.totalPlantations, 213);
    expect(t.approvedPlantations, 194);
    expect(t.fruitGardenCount, 167);
    expect(t.vineyardCount, 46);
    expect(t.totalArea, 642.56);
    expect(t.plantedArea, 613.53);
    expect(t.approvedArea, 578.57);
  });

  test('StatisticsTotals без блоков — нули, не падает', () {
    final t = StatisticsTotals.fromJson({});
    expect(t.totalArea, 0);
    expect(t.totalPlantations, 0);
  });
}
