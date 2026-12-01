import 'package:agro_employee_public/src/core/tools/uzbek_phone_formatter.dart';
import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:agro_employee_public/src/core/utils/date_utils.dart';
import 'package:agro_employee_public/src/feature/fermers/view/widgets/farmer_ui.dart';
import 'package:agro_employee_public/src/feature/fermers/vm/farmer_plantations_vm.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('initials skip leading punctuation', () {
    expect(FarmerAvatar.initials('«Oltin Vodiy Boğlari» fermer'), 'OV');
    expect(FarmerAvatar.initials('Bobur Agro F/X'), 'BA');
  });

  test('creator label drops duplicated login', () {
    expect(farmerCreatorLabel('agronom', 'agronom'), 'agronom');
    expect(farmerCreatorLabel('', 'agronom'), 'agronom');
    expect(farmerCreatorLabel('Ali Valiyev', 'ali'), 'Ali Valiyev (ali)');
  });

  test('hectares, midnight dates, phone', () {
    expect(formatHectares(1325.6), '1 325,6 ga');
    expect(DateUtils.formatDateTime(DateTime(2026, 11, 28)), '28.11.2026');
    expect(DateUtils.formatDateTime(DateTime(2026, 11, 28, 9, 5)),
        '28.11.2026 09:05');
    expect(UzbekPhoneFormatter.display('+998901234567'), '+998 90 123-45-67');
    expect(UzbekPhoneFormatter.display('12345'), '12345');
  });

  test('next link: token stays on own host', () {
    final ok = FarmerPlantationsVm.sameHostUri;
    expect(ok('/api/v1/plantations/?page=2')?.path, '/api/v1/plantations/');
    expect(ok('https://api.geoagro.uz/x/?page=3')?.queryParameters,
        {'page': '3'});
    expect(ok('http://api.geoagro.uz/x/'), isNotNull); // http за прокси
    expect(ok('https://evil.com/x/?page=2'), isNull);
    expect(ok('//evil.com/x/'), isNull);
    expect(ok('https://api.geoagro.uz.evil.com/x/'), isNull);
  });
}
