import 'package:agro_employee_public/src/core/tools/uzbek_phone_formatter.dart';
import 'package:agro_employee_public/src/core/utils/thousands_separator_input_formatter.dart';
import 'package:agro_employee_public/src/core/utils/validation_utils.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// «|» в строке — курсор.
TextEditingValue v(String s) {
  final i = s.indexOf('|');
  return TextEditingValue(
    text: s.replaceFirst('|', ''),
    selection: TextSelection.collapsed(offset: i < 0 ? s.length : i),
  );
}

String show(TextEditingValue x) =>
    x.text.replaceRange(x.selection.end, x.selection.end, '|');

/// Вставка [paste] в позицию курсора [old].
/// Выделить всё в [old] и вставить [p].
String replaceAll(TextInputFormatter f, String old, String p) => show(
    f.formatEditUpdate(
        TextEditingValue(
            text: old,
            selection: TextSelection(baseOffset: 0, extentOffset: old.length)),
        TextEditingValue(
            text: p, selection: TextSelection.collapsed(offset: p.length))));

String paste(TextInputFormatter f, String old, String paste) {
  final o = v(old);
  final at = o.selection.end;
  final text = o.text.replaceRange(at, at, paste);
  return show(f.formatEditUpdate(
      o,
      TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: at + paste.length))));
}

/// Delete после курсора: курсор не двигается.
String del(TextInputFormatter f, String old) {
  final o = v(old);
  final at = o.selection.end;
  return show(f.formatEditUpdate(
      o,
      TextEditingValue(
          text: o.text.replaceRange(at, at + 1, ''),
          selection: TextSelection.collapsed(offset: at))));
}

/// Backspace перед курсором.
String back(TextInputFormatter f, String old) {
  final o = v(old);
  final at = o.selection.end;
  return show(f.formatEditUpdate(
      o,
      TextEditingValue(
          text: o.text.replaceRange(at - 1, at, ''),
          selection: TextSelection.collapsed(offset: at - 1))));
}

void main() {
  group('UzbekPhoneFormatter', () {
    final f = UzbekPhoneFormatter();

    test('paste into prefilled +998', () {
      for (final p in [
        '+998901234567',
        '+998 (90) 123-45-67',
        '998901234567',
        '8 90 123 45 67',
        '(90) 123-45-67',
        '901234567',
      ]) {
        expect(paste(f, '+998|', p), '+998 90 123-45-67|', reason: p);
      }
      expect(paste(f, '+998|', '+998 99 812 34 56'), '+998 99 812-34-56|');
      expect(paste(f, '|', '8 90 123 45 67'), '+998 90 123-45-67|');
    });

    test('select all + paste', () {
      final o = v('+998 90 123-45-67|');
      final r = f.formatEditUpdate(
          o,
          const TextEditingValue(
              text: '998911112233',
              selection: TextSelection.collapsed(offset: 12)));
      expect(show(r), '+998 91 111-22-33|');

      // Настоящее выделение всего номера и вставка с «8»: 10 цифр — не набор.
      const full = '+998 90 123-45-67';
      for (final p in ['8 91 765 43 21', '8917654321']) {
        final s = f.formatEditUpdate(
            const TextEditingValue(
                text: full,
                selection: TextSelection(baseOffset: 0, extentOffset: 17)),
            TextEditingValue(
                text: p, selection: TextSelection.collapsed(offset: p.length)));
        expect(show(s), '+998 91 765-43-21|', reason: p);
      }
    });

    test('select all + paste same digits keeps them all', () {
      for (final p in ['+998901234567', '901234567']) {
        expect(replaceAll(f, '+998 90 123-45-67', p), '+998 90 123-45-67|',
            reason: p);
      }
    });

    test('paste fragment into full number is ignored', () {
      expect(paste(f, '+998 90| 123-45-67', '55'), '+998 90| 123-45-67');
      expect(paste(f, '+998 90 123-45-67|', '12'), '+998 90 123-45-67|');
      // Целый номер поверх набранного — заменяет его.
      expect(paste(f, '+998 90 12|3-45-67', '+998911112233'),
          '+998 91 111-22-33|');
      // 9 цифр — целый местный номер, даже если часть уже набрана.
      expect(paste(f, '+998 90|', '901234567'), '+998 90 123-45-67|');
      expect(paste(f, '+998 9|', '91 765 43 21'), '+998 91 765-43-21|');
    });

    test('typing', () {
      expect(paste(f, '+998|', '9'), '+998 9|');
      expect(paste(f, '+998 9|', '9'), '+998 99|');
      expect(paste(f, '+998 99|', '8'), '+998 99 8|');
      expect(paste(f, '+998 90 12|3-45', '7'), '+998 90 127|-34-5');
      expect(paste(f, '+998 90 123-45-67|', '1'), '+998 90 123-45-67|');
      expect(paste(f, '|+998', '9'), '+998 9|');
      // Значение из VM без форматирования.
      expect(paste(f, '+998901234567|', '1'), '+998901234567|');
    });

    test('deleting', () {
      expect(back(f, '+998 90 12|3-45-67'), '+998 90 1|34-56-7');
      expect(back(f, '+998 90 123-|45-67'), '+998 90 12|4-56-7');
      expect(back(f, '+998 90 123-45-67|'), '+998 90 123-45-6|');
      expect(back(f, '+998 9|'), '+998|');
      expect(back(f, '+998|'), '+998|');
      expect(back(f, '+998| 90'), '+998 |90');
      expect(back(f, '+998901234567|'), '+998 90 123-45-6|');
      expect(del(f, '+998 90| 123-45-67'), '+998 90| 234-56-7');
      expect(del(f, '+998 90 123|-45-67'), '+998 90 123|-56-7');
      expect(del(f, '+998| 90'), '+998 |0');
      final all = f.formatEditUpdate(
          v('+998 90 123|'), const TextEditingValue(text: ''));
      expect(all.text, '+998');
    });

    test('replace selected digit keeps caret', () {
      final r = f.formatEditUpdate(
          v('+998 90 123-45-67'),
          const TextEditingValue(
              text: '+998 90 173-45-67',
              selection: TextSelection.collapsed(offset: 10)));
      expect(show(r), '+998 90 17|3-45-67');
    });

    test('display', () {
      expect(UzbekPhoneFormatter.display('+998901234567'), '+998 90 123-45-67');
      expect(UzbekPhoneFormatter.display('12345'), '12345');
    });
  });

  group('ThousandsSeparatorInputFormatter', () {
    final f = ThousandsSeparatorInputFormatter();

    test('typing and caret by digits', () {
      expect(paste(f, '|', '1234567'), '1 234 567|');
      expect(paste(f, '1 234|', '5'), '12 345|');
      expect(paste(f, '1| 234 567', '9'), '19| 234 567');
      expect(paste(f, '|', '000123'), '123|');
      expect(paste(f, '|', '0'), '0|');
    });

    test('backspace over separator removes digit', () {
      expect(back(f, '12 |345'), '1| 345');
      expect(back(f, '1 |234'), '|234');
      expect(back(f, '1 23|4'), '12|4');
    });

    test('delete over separator removes digit to the right', () {
      expect(del(f, '12| 345'), '1 2|45');
      expect(del(f, '1| 234'), '1|34');
    });

    test('paste with fraction drops it', () {
      expect(paste(f, '|', '1 234,50'), '1 234|');
      expect(paste(f, '|', '1234.5'), '1 234|');
      expect(paste(f, '|', '1,234'), '1 234|');
    });

    test('typed , or . keeps digits', () {
      expect(paste(f, '1 2|34', ','), '1 2|34');
      expect(paste(f, '12 3|45', '.'), '12 3|45');
      expect(paste(f, '1 234|', '.'), '1 234|');
    });

    test('select all + paste', () {
      expect(replaceAll(f, '12 345', '12345'), '12 345|');
      expect(replaceAll(f, '1 234 567', '1 234,50'), '1 234|');
    });

    test('non-digit next to a single separator keeps digits', () {
      // Без digitsOnly перед форматтером «.» у разделителя ничего не стирает.
      for (final ch in ['.', ',', ' ', '-']) {
        expect(paste(f, '1 |234', ch), '1| 234', reason: ch);
        expect(paste(f, '1 234|', ch), '1 234|', reason: ch);
      }
    });

    test('max digits', () {
      expect(paste(f, '|', '9' * 20), '|');
      expect(paste(f, '999 999 999 999 999|', '9'), '999 999 999 999 999|');
    });
  });

  test('charsets accept orginfo names and addresses', () {
    for (final s in ['A.B. Karimov', 'Ali & Vali', '«Bog» (MChJ), №2']) {
      expect(ValidationUtils.nameCharsetValidator.hasMatch(s), isTrue,
          reason: s);
    }
    expect(
        ValidationUtils.addressCharsetValidator
            .hasMatch('Toşkent, Çilonzor (9-kvartal), uy №12: 3-xonadon'),
        isTrue);
    expect(ValidationUtils.nameCharsetValidator.hasMatch('<b>'), isFalse);
  });
}
