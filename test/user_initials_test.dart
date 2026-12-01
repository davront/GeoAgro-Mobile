import 'package:agro_employee_public/src/feature/home/view/widgets/home_drower.dart'
    show userInitials;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('инициалы одинаковые в меню и профиле', () {
    expect(userInitials('Aziz Karimov'), 'AK');
    expect(userInitials('  aziz   bek  karimov '), 'AK');
    expect(userInitials('Şoxruh'), 'ŞO');
    expect(userInitials('A'), 'A');
    expect(userInitials(''), 'GA');
    expect(userInitials('   '), 'GA');
  });
}
