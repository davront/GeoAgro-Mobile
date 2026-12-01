import 'dart:math' as math;

import 'package:flutter/services.dart';

/// Форматтер для узбекских номеров телефонов в формате +998 xx xxx-xx-xx
class UzbekPhoneFormatter extends TextInputFormatter {
  static const _prefix = '+998';

  /// Номер для показа: «+998901234567» → «+998 90 123-45-67». Не узбекский
  /// или неполный номер — как есть.
  static String display(String raw) {
    final digits = _digits(raw);
    if (digits.length != 12 || !digits.startsWith('998')) return raw;
    return UzbekPhoneFormatter()
        .formatEditUpdate(
            TextEditingValue.empty, TextEditingValue(text: digits))
        .text;
  }

  static String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

  /// Локальные цифры (без «+998»), если префикс на месте.
  static String _local(String t) =>
      _digits(t.startsWith(_prefix) ? t.substring(_prefix.length) : t);

  /// Что вставили на место выделения (или курсора) старого значения; null,
  /// если по выделениям этого не понять.
  static String? _inserted(TextEditingValue o, TextEditingValue v) {
    final from = o.selection.start, to = v.selection.end;
    if (!o.selection.isValid || !v.selection.isValid) return null;
    if (from > to || to > v.text.length) return null;
    return v.text.substring(from, to);
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final old = oldValue.text;
    var text = newValue.text;
    var cursor = newValue.selection.isValid
        ? newValue.selection.end.clamp(0, text.length)
        : text.length;
    final removed = old.length - text.length;
    final atEnd = cursor == text.length;

    // Правка задела «+998» (Backspace по нему, набор перед ним, выделить всё
    // и стереть/вставить): префикс не трогаем, остальное применяем после него.
    if (old.startsWith(_prefix) && !text.startsWith(_prefix)) {
      var s = 0;
      while (s < old.length && s < text.length && old[s] == text[s]) {
        s++;
      }
      var e = 0;
      while (e < old.length - s &&
          e < text.length - s &&
          old[old.length - 1 - e] == text[text.length - 1 - e]) {
        e++;
      }
      final inserted = text.substring(s, text.length - e);
      text = _prefix +
          inserted +
          old.substring(math.max(old.length - e, _prefix.length));
      cursor = _prefix.length + inserted.length;
    }

    final p = text.startsWith(_prefix) ? _prefix.length : 0;
    var local = _digits(text.substring(p));
    // n — сколько локальных цифр левее курсора.
    var n = atEnd
        ? local.length
        : _digits(text.substring(p, math.max(cursor, p))).length;
    final oldLocal = _local(old);

    // Стёрли пробел/дефис: цифры те же — стираем соседнюю цифру. Курсор
    // не сдвинулся — это Delete, цифру справа; иначе Backspace, слева.
    // Только одиночное стирание: вставка тех же цифр поверх выделения —
    // не Backspace.
    if (oldValue.selection.isCollapsed && removed == 1 && local == oldLocal) {
      if (newValue.selection.end == oldValue.selection.end) {
        if (n < local.length) {
          local = local.substring(0, n) + local.substring(n + 1);
        }
      } else if (n > 0) {
        local = local.substring(0, n - 1) + local.substring(n);
        n--;
      }
    }

    if (local.length > 9) {
      // Полный номер вставили целиком: последние 9 цифр снимают «+998»,
      // «998» и старую «8»; 9 цифр — это уже целый местный номер. Лишняя
      // цифра при наборе или вставка куска в набранный номер — игнорируем,
      // иначе молча потеряли бы цифры.
      final pasted = _digits(_inserted(oldValue, newValue) ?? text);
      if (pasted.length < 9) return oldValue;
      local = pasted.substring(pasted.length - 9);
      n = 9;
    }

    final buf = StringBuffer(_prefix);
    var offset = local.isEmpty ? buf.length : buf.length + 1;
    for (var i = 0; i < local.length; i++) {
      buf.write(switch (i) { 0 || 2 => ' ', 5 || 7 => '-', _ => '' });
      buf.write(local[i]);
      if (i + 1 == n) offset = buf.length;
    }

    return TextEditingValue(
      text: buf.toString(),
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
