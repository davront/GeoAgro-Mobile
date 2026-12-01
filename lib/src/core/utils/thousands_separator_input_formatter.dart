import 'package:flutter/services.dart';

class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  final String separator;

  /// Больше цифр не принимаем: сумма должна влезать в int.tryParse.
  final int maxDigits;

  ThousandsSeparatorInputFormatter({this.separator = ' ', this.maxDigits = 15});

  static String _digits(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Вставили сумму с копейками («1 234,50»): дробную часть отбрасываем,
    // иначе цифры склеятся и сумма вырастет в 100 раз. Только при вставке:
    // нечаянная «,» перед последними цифрами не должна их стирать.
    final o = oldValue.selection, s = newValue.selection;
    final inserted = o.isValid && s.isValid
        ? s.end - o.start
        : newValue.text.length - oldValue.text.length;
    final text = inserted > 1
        ? newValue.text.replaceFirst(RegExp(r'[.,]\d{1,2}$'), '')
        : newValue.text;
    final cursor = newValue.selection.isValid
        ? newValue.selection.end.clamp(0, text.length)
        : text.length;
    var digits = _digits(text);
    // n — сколько цифр левее курсора; курсор ставим после n-й цифры.
    var n = _digits(text.substring(0, cursor)).length;

    // Стёрли разделитель: текст — старый без одного разделителя у курсора
    // (не вставка поверх выделения). Стираем соседнюю цифру. Курсор не
    // сдвинулся — это Delete, цифру справа; иначе Backspace, слева.
    // Не ставить перед ним FilteringTextInputFormatter.digitsOnly: снятые
    // им «.» и пробелы неотличимы от Backspace по разделителю, и цифра
    // пропадёт («1 |234» + «.» → «|234»). Нецифры форматтер снимает сам.
    final old = oldValue.text, c = s.end;
    if (o.isCollapsed &&
        c >= 0 &&
        c < old.length &&
        old[c] == separator &&
        text == old.substring(0, c) + old.substring(c + 1)) {
      if (newValue.selection.end == oldValue.selection.end) {
        if (n < digits.length) {
          digits = digits.substring(0, n) + digits.substring(n + 1);
        }
      } else if (n > 0) {
        digits = digits.substring(0, n - 1) + digits.substring(n);
        n--;
      }
    }

    // Ведущие нули: «000123» → «123», одиночный «0» остаётся.
    final zeros = RegExp(r'^0+(?=\d)').stringMatch(digits)?.length ?? 0;
    digits = digits.substring(zeros);
    n = (n - zeros).clamp(0, digits.length);

    if (digits.length > maxDigits) return oldValue;
    if (digits.isEmpty) {
      return const TextEditingValue(
          text: '', selection: TextSelection.collapsed(offset: 0));
    }

    final formatted = _groupDigits(digits, separator);
    var offset = 0;
    for (var seen = 0; seen < n; offset++) {
      if ('0123456789'.contains(formatted[offset])) seen++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: offset),
    );
  }

  static String _groupDigits(String digits, String sep) {
    final buffer = StringBuffer();
    int count = 0;
    for (int i = digits.length - 1; i >= 0; i--) {
      buffer.write(digits[i]);
      count++;
      if (count % 3 == 0 && i != 0) {
        buffer.write(sep);
      }
    }
    return buffer.toString().split('').reversed.join();
  }

  // Helper to format any numeric string by grouping digits. Non-digits are removed first.
  static String formatDigits(String value, {String separator = ' '}) {
    final onlyDigits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (onlyDigits.isEmpty) return '';
    return _groupDigits(onlyDigits, separator);
  }
}
