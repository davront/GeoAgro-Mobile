import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_employee_public/src/core/storage/app_storage.dart';

/// isSpecialUser/limitKm не берутся из открытых prefs: правка XML на root
/// не должна открывать галерею или снимать лимит до полигона.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('подложенные в prefs значения игнорируются', () async {
    SharedPreferences.setMockInitialValues(
        {'isSpecialUser': true, 'limitKm': 99999.0});

    expect(await AppStorage.$readBool(key: StorageKey.isSpecialUser), isNull);
    expect(await AppStorage.$readDouble(key: StorageKey.limitKm), isNull);
  });

  test('запись идёт в secure storage, prefs чистятся', () async {
    SharedPreferences.setMockInitialValues({'isSpecialUser': false});

    await AppStorage.$writeBool(key: StorageKey.isSpecialUser, value: true);
    await AppStorage.$writeDouble(key: StorageKey.limitKm, value: 2.5);

    expect(await AppStorage.$readBool(key: StorageKey.isSpecialUser), isTrue);
    expect(await AppStorage.$readDouble(key: StorageKey.limitKm), 2.5);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('isSpecialUser'), isFalse);

    await AppStorage.$delete(key: StorageKey.limitKm);
    expect(await AppStorage.$readDouble(key: StorageKey.limitKm), isNull);
  });
}
