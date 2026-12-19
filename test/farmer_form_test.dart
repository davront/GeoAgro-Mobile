import 'package:agro_employee_public/src/core/utils/validation_utils.dart';
import 'package:agro_employee_public/src/data/model/response/api_response.dart';
import 'package:agro_employee_public/src/feature/fermers/vm/farmer_form_vm.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/src/feature/fermers/view/widgets/farmer_form.dart';
import 'package:flutter_test/flutter_test.dart';

class _Form extends ChangeNotifier with FarmerFormVm {
  @override
  bool get validatesInn => true;
}

void main() {
  _widgetTests();

  group('phone mask and rule', () {
    test('server number shown in the mask', () {
      expect(FarmerValidators.phoneText('+998901234567'), '+998 90 123-45-67');
      expect(FarmerValidators.phoneText('901234567'), '+998 90 123-45-67');
      // Местный номер с оператором 99 сам начинается с 998.
      expect(FarmerValidators.phoneText('998123456'), '+998 99 812-34-56');
      expect(FarmerValidators.phoneText(null), '+998');
    });

    test('rule', () {
      expect(FarmerValidators.phone('+998'), contains('böş'));
      expect(FarmerValidators.phone('+998 90 123-45-67'), isNull);
      expect(FarmerValidators.phone('+998 99 812-34-56'), isNull);
      expect(FarmerValidators.phone('+998 71 123-45-67'), isNull);
      // 9 цифр всего — это не полный номер.
      expect(FarmerValidators.phone('+998 90 123-4'), contains('formatida'));
      expect(
          FarmerValidators.phone('+998 00 000-00-00'), "Operator kodi notöğri");
      expect(
          FarmerValidators.phone('+998 89 123-45-67'), "Operator kodi notöğri");
    });
  });

  test('other rules use one verb and the field label', () {
    final now = DateTime(2026, 11, 26);
    expect(FarmerValidators.establishedYear('', now: now),
        "Yaratilgan yili böş bölmasligi kerak");
    expect(FarmerValidators.establishedYear('202', now: now),
        "Yaratilgan yili 4 ta raqamdan iborat bölişi kerak");
    expect(
        FarmerValidators.establishedYear('2027', now: now), contains('2026'));
    expect(
        FarmerValidators.establishedYear('1899', now: now), contains('1900'));
    expect(FarmerValidators.establishedYear('2020', now: now), isNull);
    expect(FarmerValidators.inn('30220850'), contains('9 ta'));
    expect(FarmerValidators.inn('302208505'), isNull);
    expect(FarmerValidators.address('Toş'), contains('5 ta'));
    expect(FarmerValidators.personOrOrg('A', 'Rahbar ismi'), contains('2 ta'));
    expect(FarmerValidators.personOrOrg('Bobur «Agro»', 'X'), isNull);
  });

  test('orginfo autofill passes the input charset and length', () {
    final name = ValidationUtils.nameCharsetFormatter;
    expect(FarmerValidators.autofill('Agro+ #5  <MChJ>', name, 100),
        'Agro 5 MChJ');
    expect(FarmerValidators.autofill('a' * 150, name, 100).length, 100);
    expect(
        FarmerValidators.autofill(
            'Toshkent sh., 5-uy', ValidationUtils.addressCharsetFormatter, 200),
        'Toshkent sh., 5-uy');
  });

  group('form state', () {
    late _Form f;
    setUp(() {
      f = _Form();
      f.phoneNumber.text = '+998';
      f.attachValidation();
    });
    tearDown(() => f.dispose());

    test('no error while typing, shown after blur, cleared when valid', () {
      f.name.text = 'A';
      expect(f.nameError, isNull);
      f.touch(f.name);
      expect(f.nameError, contains('2 ta'));
      f.name.text = 'Ab';
      expect(f.nameError, isNull);
    });

    test('focus without typing shows nothing', () {
      f.name.selection = const TextSelection.collapsed(offset: 0);
      f.touch(f.name);
      f.touch(f.phoneNumber);
      expect(f.nameError, isNull);
      expect(f.phoneNumberError, isNull);
    });

    test('submit shows all errors, first one in screen order', () {
      expect(f.validateAll(), isFalse);
      expect(f.firstInvalid, f.inn);
      expect(f.addressError, isNotNull);
      // После отправки ошибка обновляется на лету.
      f.name.text = 'A';
      expect(f.nameError, contains('2 ta'));
    });

    test('changing INN drops the stale lookup message', () {
      f.orgInfoError = "Bu INN böyiça taşkilot topilmadi";
      f.inn.text = '3';
      expect(f.orgInfoError, isNull);
    });

    test('400 field errors land on fields', () {
      final msg = f.serverError(
        ApiResponse(statusCode: 400, data: {
          'inn': ['farmer with this inn already exists.'],
          'phone_number': ['Invalid'],
        }),
        innTaken: "Bu INN bilan fermer allaqaçon mavjud",
      );
      expect(msg, "Iltimos, belgilangan maydonlarni tekşiring");
      expect(f.innError, "Bu INN bilan fermer allaqaçon mavjud");
      expect(f.phoneNumberError, 'Invalid');
      expect(f.firstInvalid, f.inn);
    });

    test('non-field 400 from backend is shown as is', () {
      expect(
          f.serverError(ApiResponse(statusCode: 400, data: {
            'non_field_errors': ['Фермер с таким ИНН уже существует.'],
          })),
          'Фермер с таким ИНН уже существует.');
    });

    test('offline message is shown, raw 400 body is not', () {
      expect(
          f.serverError(ApiResponse(
              statusCode: 500,
              data: {'message': "Internet bilan boğlanib bölmadi."})),
          "Internet bilan boğlanib bölmadi.");
      expect(f.serverError(ApiResponse(statusCode: 500, data: '<html>')),
          startsWith("Serverda xatolik"));
      expect(
          f.serverError(
              ApiResponse(statusCode: 400, data: {'detail': 'Traceback…'})),
          startsWith("Yuborilgan maʼlumot notöğri"));
    });
  });

  test('no notify after dispose', () {
    final f = _Form()..attachValidation();
    f.dispose();
    expect(() => f.notifyListeners(), returnsNormally);
    expect(() => f.touch(f.name, force: true), returnsNormally);
  });
}

// Виджет-проверка: уход фокуса с поля зовёт onBlur (Focus-обёртка не
// перехватывает фокус у TextField).
void _widgetTests() {
  testWidgets('blur calls onBlur, helper text is neutral', (tester) async {
    final a = TextEditingController();
    final b = TextEditingController();
    var blurs = 0;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      child: MaterialApp(
        theme: ThemeData(extensions: const [AdaptiveColors.light]),
        home: Scaffold(
          body: Column(children: [
            FarmerFormField(
              label: "INN",
              controller: a,
              shakeTrigger: 0,
              helperText: "topilmadi",
              onBlur: () => blurs++,
            ),
            FarmerFormField(label: "B", controller: b, shakeTrigger: 0),
          ]),
        ),
      ),
    ));
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    expect(blurs, 0);
    await tester.tap(find.byType(TextField).last);
    await tester.pump();
    expect(blurs, 1);
    final helper = tester.widget<Text>(find.text("topilmadi"));
    expect(helper.style?.color, AdaptiveColors.light.textSecondary);
  });
}
