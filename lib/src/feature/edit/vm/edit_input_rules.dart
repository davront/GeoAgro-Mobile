import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/services.dart';

import '../../../core/utils/uz_text.dart' show uzSearchKey;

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

/// Общая для create и edit: лишние символы убираем, «125a» = «125A».
String normalizeKontur(String v) =>
    v.replaceAll(RegExp(r'[^0-9a-zA-Z]'), '').toUpperCase();

/// Лимит PDF договора/решения. ponytail: лимит угадан, сверить с бэком.
const maxDocFileBytes = 10 * 1024 * 1024;

/// Сколько первых байт читаем в поисках «%PDF-»: спецификация допускает
/// мусор перед заголовком в пределах первых 1024 байт.
const pdfHeaderWindow = 1024;

/// Текст ошибки для выбранного PDF или null. [head] — первые байты файла
/// (до [pdfHeaderWindow]): «%PDF-» должен найтись среди них.
String? docFileProblem({required int size, required List<int> head}) {
  if (size > maxDocFileBytes) return "Fayl hajmi 10 MB dan oşmasligi kerak";
  const magic = [0x25, 0x50, 0x44, 0x46, 0x2D]; // %PDF-
  final end = head.length < pdfHeaderWindow ? head.length : pdfHeaderWindow;
  for (var i = 0; i + magic.length <= end; i++) {
    var hit = true;
    for (var j = 0; j < magic.length && hit; j++) {
      hit = head[i + j] == magic[j];
    }
    if (hit) return null;
  }
  return "Faqat PDF fayl tanlang";
}

/// Проверка выбранного PDF на диске (create и edit). Размер и сигнатура —
/// сразу: многомегабайтный скан или переименованный файл иначе всплыли бы
/// только после сохранения.
Future<String?> checkDocFile(String path) async {
  if (!path.toLowerCase().endsWith('.pdf')) return "Faqat PDF fayl tanlang";
  try {
    final file = File(path);
    final size = await file.length();
    final head = size > maxDocFileBytes
        ? const <int>[]
        : await file.openRead(0, pdfHeaderWindow).expand((b) => b).toList();
    return docFileProblem(size: size, head: head);
  } catch (e) {
    if (kDebugMode) debugPrint('checkDocFile: read failed: $e');
    return "Faylni öqib bölmadi";
  }
}

/// Год (посадки, субсидии) раньше года сада. Без одного из годов
/// сверять не с чем — не ошибка.
bool yearBeforeGarden(int? year, int? gardenYear) =>
    year != null && gardenYear != null && year < gardenYear;

/// Минимум фото плантации (create и edit): основное + по одному на каждую
/// меву, lalmi-землю, oçiq maydon > 0, tomçilab suğoriş, şpaller, suv havzasi.
int minPhotosRequired({
  required int fruits,
  required bool lalmi,
  required double emptyArea,
  required bool drip,
  required bool trellis,
  required bool reservoir,
}) =>
    1 +
    fruits +
    [lalmi, emptyArea > 0, drip, trellis, reservoir].where((b) => b).length;

/// Площадь мевы в «Umumiy maydon»: iqtisodiy samarasiz — её отдельная
/// площадь, иначе обычная. null у флага — обычная мева: create так её и
/// отправляет (`?? false`), а списки/шторки проверяют `== true`.
double fruitAreaOf(
        {bool? iqtisodiysamarasiz,
        double? area,
        double? economicInefficientArea}) =>
    (iqtisodiysamarasiz == true ? economicInefficientArea : area) ?? 0.0;

/// Обязательный подтип выбранного типа плантации (create и edit): бог без
/// вида, интенсив без подтипа, узум и теплица без вида. Первая ошибка —
/// (ключ поля, текст) или null. Сам тип (`plantation_type`) не проверяем.
/// Без подтипа интенсивный сад потом не сохранить в правке, поэтому
/// проверка общая.
(String, String)? typeChoiceProblem({
  required int? plantationType,
  required int? bogType,
  required int? bogSubtype,
  required int? uzumType,
  required int? issiqxonaType,
}) {
  if (plantationType == 1) {
    if (bogType == null) return ('type_choice', "Boğ turini tanlang");
    if (bogType == 1 && bogSubtype == null) {
      return ('subtype', "Intensiv boğ turini tanlang");
    }
  } else if (plantationType == 2) {
    if (uzumType == null) return ('type_choice', "Uzumzor turini tanlang");
  } else if (plantationType == 3) {
    if (issiqxonaType == null) {
      return ('type_choice', "Issiqxona turini tanlang");
    }
  }
  return null;
}

/// Имя из справочника и из плантации/черновика могут быть в разных
/// алфавитах (бэк присылает меву именем, без id).
bool sameRefName(String? a, String? b) =>
    a != null && b != null && uzSearchKey(a) == uzSearchKey(b);

/// Схема посадки «4X2», «4x2», «4×2», «4*2» → поля (с запятой) или null.
(String, String)? splitSchema(String? schema) {
  final parts = (schema ?? '').split(RegExp(r'[xX×*]'));
  if (parts.length != 2) return null;
  String field(String v) => v.trim().replaceAll('.', ',');
  return (field(parts[0]), field(parts[1]));
}
