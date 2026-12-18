import 'package:agro_employee_public/src/feature/edit/vm/edit_input_rules.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue _v(String text, [int? offset]) => TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset ?? text.length),
    );

void main() {
  group('EditDecimalFormatter', () {
    const f = EditDecimalFormatter();
    TextEditingValue type(String old, String next, [int? offset]) =>
        f.formatEditUpdate(_v(old), _v(next, offset));

    test('точка показывается запятой, курсор на месте', () {
      final r = type('12', '1.2', 2);
      expect(r.text, '1,2');
      expect(r.selection.extentOffset, 2);
    });

    test('второй разделитель не вводится', () {
      expect(type('1,2', '1,2,').text, '1,2');
      expect(type('1,2', '1,2.').text, '1,2');
      expect(type('2', '2..').text, '2');
    });

    test('лишние символы отбрасываются, курсор смещается', () {
      final r = type('12', '1a2', 2);
      expect(r.text, '12');
      expect(r.selection.extentOffset, 1);
      expect(type('', '-5').text, '5');
    });

    test('знаки после запятой ограничены', () {
      expect(type('1,2345', '1,23456').text, '1,2345');
      const two = EditDecimalFormatter(maxDecimals: 2);
      expect(two.formatEditUpdate(_v('1,25'), _v('1,253')).text, '1,25');
    });

    test('значение длиннее лимита можно стирать, но не удлинять', () {
      expect(type('0,12345', '0,1234').text, '0,1234');
      expect(type('0,12345', '0,123456').text, '0,12345');
      expect(type('0,12345', '10,12345', 1).text, '10,12345');
      expect(type('1234567', '123456').text, '123456');
      expect(type('1234567', '12345678').text, '1234567');
    });

    test('целая часть ограничена', () {
      expect(type('123456', '1234567').text, '123456');
    });

    test('ведущие нули убираются, «0,5» остаётся', () {
      final r = type('0', '05');
      expect(r.text, '5');
      expect(r.selection.extentOffset, 1);
      expect(type('0', '0,').text, '0,');
      expect(type('0,', '0,5').text, '0,5');
      expect(type('0', '00').text, '0');
    });

    test('правка в середине не уводит курсор в конец', () {
      // «12,5» → вместо «2» набрали «3» в середине.
      final r = type('1,5', '13,5', 2);
      expect(r.text, '13,5');
      expect(r.selection.extentOffset, 2);
    });

    test('допустимый ввод возвращается как есть (композиция IME цела)', () {
      final next = TextEditingValue(
        text: '12',
        selection: const TextSelection.collapsed(offset: 2),
        composing: const TextRange(start: 0, end: 2),
      );
      expect(identical(f.formatEditUpdate(_v('1'), next), next), isTrue);
    });
  });

  group('kontur', () {
    test('нормализация', () {
      expect(normalizeKontur(' 125a '), '125A');
    });

    String apply(String text) => konturInputFormatters
        .fold<TextEditingValue>(
            _v(text), (v, f) => f.formatEditUpdate(_v(''), v))
        .text;

    test('фильтр символов и длины', () {
      expect(apply('12 5а😀A'), '125A');
      expect(apply('A' * 30).length, konturMaxLength);
    });
  });

  group('docFileProblem', () {
    const pdf = [0x25, 0x50, 0x44, 0x46, 0x2D];

    test('настоящий PDF', () {
      expect(docFileProblem(size: 1000, head: pdf), isNull);
    });

    test('переименованный файл', () {
      expect(docFileProblem(size: 1000, head: [0xFF, 0xD8, 0xFF, 0, 0]),
          isNotNull);
      expect(docFileProblem(size: 3, head: [0x25, 0x50, 0x44]), isNotNull);
    });

    test('«%PDF-» не с нулевого байта — в пределах 1024', () {
      List<int> at(int offset) => [...List.filled(offset, 0x20), ...pdf];
      expect(docFileProblem(size: 1000, head: at(3)), isNull);
      expect(docFileProblem(size: 2000, head: at(1019)), isNull);
      expect(docFileProblem(size: 2000, head: at(1020)), isNotNull);
    });

    test('слишком большой', () {
      expect(docFileProblem(size: maxDocFileBytes + 1, head: pdf), isNotNull);
      expect(docFileProblem(size: maxDocFileBytes, head: pdf), isNull);
    });
  });

  test('splitSchema: все разделители, точка → запятая, мусор → null', () {
    expect(splitSchema('4X2'), ('4', '2'));
    expect(splitSchema('4x2'), ('4', '2'));
    expect(splitSchema('3.5 × 1.5'), ('3,5', '1,5'));
    expect(splitSchema('4*2'), ('4', '2'));
    expect(splitSchema(null), isNull);
    expect(splitSchema('42'), isNull);
  });
}
