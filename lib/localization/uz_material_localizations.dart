import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import '../src/core/utils/uz_text.dart';
import 'app_strings.dart';

/// Строки Material (подсказки, TalkBack, пикеры, меню выделения) на новом
/// алфавите: у Flutter `uz` — на старом («Bekor qilish» рядом с нашим
/// «Bekor qiliş»). Переопределено только то, что приложение может показать
/// или прочитать вслух; остальное — из MaterialLocalizationUz.
class UzMaterialLocalizations extends MaterialLocalizationUz {
  const UzMaterialLocalizations({
    required super.fullYearFormat,
    required super.compactDateFormat,
    required super.shortDateFormat,
    required super.mediumDateFormat,
    required super.longDateFormat,
    required super.yearMonthFormat,
    required super.shortMonthDayFormat,
    required super.decimalFormat,
    required super.twoDigitZeroPaddedFormat,
  });

  static const LocalizationsDelegate<MaterialLocalizations> delegate =
      _Delegate();

  @override
  String get alertDialogLabel => 'Ogohlantiriş';
  @override
  String get backButtonTooltip => AppStrings.buttonBack;
  @override
  String get calendarModeButtonLabel => 'Taqvimda oçiş';
  @override
  String get cancelButtonLabel => AppStrings.buttonCancel;
  @override
  String get clearButtonTooltip => 'Matnni tozalaş';
  @override
  String get closeButtonLabel => 'Yopiş';
  @override
  String get closeButtonTooltip => 'Yopiş';
  @override
  String get collapsedIconTapHint => 'Yoyiş';
  @override
  String get continueButtonLabel => 'Davom etiş';
  @override
  String get copyButtonLabel => 'Nusxa oliş';
  @override
  String get cutButtonLabel => 'Kesib oliş';
  @override
  String get dateOutOfRangeLabel => 'Diapazondan taşqarida.';
  @override
  String get dateRangeEndDateSemanticLabelRaw => r'Tugaş sanasi: $fullDate';
  @override
  String get dateRangeEndLabel => 'Tugaş sanasi';
  @override
  String get dateRangeStartDateSemanticLabelRaw =>
      r'Boşlaniş sanasi: $fullDate';
  @override
  String get dateRangeStartLabel => 'Boşlaniş sanasi';
  @override
  String get deleteButtonTooltip => AppStrings.buttonDelete;
  @override
  String get dialModeButtonLabel => 'Vaqtni burab tanlaş rejimi';
  @override
  String get expandedHint => 'Yiğilgan';
  @override
  String get expandedIconTapHint => 'Kiçraytiriş';
  @override
  String get expansionTileCollapsedHint => 'yoyiş uçun ikki marta bosing';
  @override
  String get expansionTileCollapsedTapHint => 'Batafsil köriş uçun yoying';
  @override
  String get expansionTileExpandedHint => 'yiğiş uçun ikki marta bosing';
  @override
  String get expansionTileExpandedTapHint => 'Yiğiş';
  @override
  String get inputDateModeButtonLabel => 'Mustaqil kiritiş';
  @override
  String get inputTimeModeButtonLabel => 'Vaqtni yozib tanlaş rejimi';
  @override
  String get lookUpButtonLabel => 'Qidiriş';
  @override
  String get menuDismissLabel => 'Menyuni yopiş';
  @override
  String get modalBarrierDismissLabel => 'Yopiş';
  @override
  String get openAppDrawerTooltip => 'Navigatsiya menyusini oçiş';
  @override
  String get pasteButtonLabel => 'Joylaş';
  @override
  String get refreshIndicatorSemanticLabel => 'Yangilaş';
  @override
  String get saveButtonLabel => AppStrings.buttonSave;
  @override
  String get scanTextButtonLabel => 'Matnni skanerlaş';
  @override
  String get scrimOnTapHintRaw => r'Yopiş: $modalRouteContentName';
  @override
  String get searchFieldLabel => AppStrings.buttonSearch;
  @override
  String get searchWebButtonLabel => 'Internetdan qidiriş';
  @override
  String get selectAllButtonLabel => 'Barçasini tanlaş';
  @override
  String get shareButtonLabel => 'Ulaşiş';
  @override
  String get showMenuTooltip => 'Menyuni körsatiş';

  // Дни недели в intl 'uz' на старом алфавите: «Dush», «chorshanba», «C».
  @override
  String formatMediumDate(DateTime date) =>
      toNewUzLatin(super.formatMediumDate(date));
  @override
  String formatFullDate(DateTime date) =>
      toNewUzLatin(super.formatFullDate(date));
  @override
  List<String> get narrowWeekdays =>
      [for (final d in super.narrowWeekdays) d == 'C' ? 'Ç' : d];
}

class _Delegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _Delegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'uz';

  /// Базовый делегат грузит intl-данные дат; SynchronousFuture.then —
  /// синхронно, первый кадр не ждёт.
  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      GlobalMaterialLocalizations.delegate.load(locale).then((_) {
        const n = 'uz';
        return UzMaterialLocalizations(
          fullYearFormat: intl.DateFormat.y(n),
          compactDateFormat: intl.DateFormat.yMd(n),
          shortDateFormat: intl.DateFormat.yMMMd(n),
          mediumDateFormat: intl.DateFormat.MMMEd(n),
          longDateFormat: intl.DateFormat.yMMMMEEEEd(n),
          yearMonthFormat: intl.DateFormat.yMMMM(n),
          shortMonthDayFormat: intl.DateFormat.MMMd(n),
          decimalFormat: intl.NumberFormat.decimalPattern(n),
          twoDigitZeroPaddedFormat: intl.NumberFormat('00', n),
        );
      });

  @override
  bool shouldReload(_Delegate old) => false;
}
