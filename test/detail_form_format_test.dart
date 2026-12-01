import 'package:agro_employee_public/src/feature/detail_page/view/widgets/form_style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue _v(String text, [int? cursor]) => TextEditingValue(
    text: text, selection: TextSelection.collapsed(offset: cursor ?? text.length));

/// Ввод [next] поверх [prev] через форматтер — что останется в поле.
String _type(TextInputFormatter f, String prev, String next) =>
    f.formatEditUpdate(_v(prev), _v(next)).text;

void main() {
  group('decimalFormatter', () {
    final f = decimalFormatter();

    test('принимает число по ходу набора, точку показывает запятой', () {
      for (final ok in ['', '1', '1,25', '5,', '123456,1234']) {
        expect(_type(f, '', ok), ok, reason: ok);
      }
      expect(_type(f, '', '12.5'), '12,5');
      expect(_type(f, '', '.5'), ',5');
    });

    test('отбрасывает лишние разделители, знаки и цифры', () {
      for (final bad in ['1.2.3', '1,5,', '..', '1.23456', '1234567']) {
        expect(_type(f, '1', bad), '1', reason: bad);
      }
      expect(_type(f, '', '-1'), '1');
      expect(_type(f, '', '4x2'), '42');
    });

    test('вставка «12,5 ga» и «1 234,5» — без пробелов и единицы', () {
      expect(_type(f, '', '12,5 ga'), '12,5');
      expect(_type(f, '', '1\u00a0234,5'), '1234,5');
      expect(_type(f, '', '1\u202f234,5 ga'), '1234,5');
    });

    test('правка в середине сохраняет курсор', () {
      final r = f.formatEditUpdate(_v('12,5', 1), _v('152,5', 2));
      expect(r.text, '152,5');
      expect(r.selection.extentOffset, 2);
    });

    test('лимиты под поле — как в edit', () {
      final sxema = decimalFormatter(digits: 3, decimals: 2);
      expect(_type(sxema, '', '2.25'), '2,25');
      expect(_type(sxema, '123', '1234'), '123');
      expect(_type(sxema, '2,2', '2,255'), '2,2');
    });

    test('«5,» и «,5» разбираются после замены запятой', () {
      expect(double.tryParse('5,'.replaceAll(',', '.')), 5);
      expect(double.tryParse(',5'.replaceAll(',', '.')), 0.5);
    });
  });

  test('formatFormNumber — как formatHectares', () {
    expect(formatFormNumber(null), '—');
    expect(formatFormNumber(12), '12');
    expect(formatFormNumber(12.0), '12');
    expect(formatFormNumber(1234.5), matches(RegExp(r'^1\s234,5$')));
  });

}
