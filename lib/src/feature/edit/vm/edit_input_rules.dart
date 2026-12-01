import 'package:flutter/services.dart';

/// Площадь, объём, тонны, схема: цифры и один десятичный разделитель.
/// Точку показываем запятой (как formatHectares); при разборе `_norm`
/// возвращает точку. Второй разделитель, знак сверх [maxDecimals] и цифра
/// сверх [maxIntDigits] не вводятся (если их не было и до правки); ведущие
/// нули убираются («05» → «5»).
/// Курсор остаётся на месте — правка в середине числа не уводит его в конец.
class EditDecimalFormatter extends TextInputFormatter {
  final int maxIntDigits;
  final int maxDecimals;

  const EditDecimalFormatter({this.maxIntDigits = 6, this.maxDecimals = 4});

  static final _allowed = RegExp(r'[0-9,]');

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final raw = newValue.text.replaceAll('.', ',');
    var offset = newValue.selection.isValid
        ? newValue.selection.extentOffset
        : raw.length;
    final buf = StringBuffer();
    for (var i = 0; i < raw.length; i++) {
      if (_allowed.hasMatch(raw[i])) {
        buf.write(raw[i]);
      } else if (i < offset) {
        offset--;
      }
    }
    var text = buf.toString();

    final parts = text.split(',');
    if (parts.length > 2) return oldValue;
    // Значение с сервера бывает длиннее лимита («0,12345»): правка, которая
    // не добавляет лишних знаков (Backspace), проходит.
    final old = oldValue.text.replaceAll('.', ',').split(',');
    int decimals(List<String> p) => p.length > 1 ? p[1].length : 0;
    if (decimals(parts) > maxDecimals && decimals(parts) > decimals(old)) {
      return oldValue;
    }
    var zeros = 0;
    while (zeros < parts[0].length - 1 && parts[0][zeros] == '0') {
      zeros++;
    }
    final intDigits = parts[0].length - zeros;
    if (intDigits > maxIntDigits && intDigits > old[0].length) return oldValue;
    if (zeros > 0) {
      text = text.substring(zeros);
      offset -= zeros;
    }

    if (text == newValue.text) return newValue;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset.clamp(0, text.length)),
    );
  }
}

/// Номер контура: латиница и цифры, верхний регистр («125a» = «125A»).
final konturInputFormatters = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp(r'[0-9A-Za-z]')),
  LengthLimitingTextInputFormatter(konturMaxLength),
];
const konturMaxLength = 20;

String normalizeKontur(String v) => v.trim().toUpperCase();

/// Лимит PDF договора/решения. ponytail: лимит угадан, сверить с бэком.
const maxDocFileBytes = 10 * 1024 * 1024;

/// Текст ошибки для выбранного PDF или null. [head] — первые байты файла:
/// у настоящего PDF они начинаются с «%PDF-».
String? docFileProblem({required int size, required List<int> head}) {
  if (size > maxDocFileBytes) return "Fayl hajmi 10 MB dan oşmasligi kerak";
  const magic = [0x25, 0x50, 0x44, 0x46, 0x2D]; // %PDF-
  if (head.length < magic.length) return "Faqat PDF fayl tanlang";
  for (var i = 0; i < magic.length; i++) {
    if (head[i] != magic[i]) return "Faqat PDF fayl tanlang";
  }
  return null;
}
