import 'package:intl/intl.dart';

/// Дата посадки зоны для показа. Старые зоны бэк перенёс с датой 1 января
/// (известен только год), поэтому 1 января показываем как год. Нет даты
/// (старые снимки prev_data) — показываем planted_year.
String plantedDateLabel(String? plantedDate, int? plantedYear) {
  final date = plantedDate == null ? null : DateTime.tryParse(plantedDate);
  if (date == null) return plantedYear?.toString() ?? '';
  if (date.month == 1 && date.day == 1) return date.year.toString();
  return DateFormat('dd.MM.yyyy').format(date);
}

/// Дата посадки, выбранная в форме зоны → planted_date (YYYY-MM-DD).
/// Отдельная функция: класс DateUtils конфликтует с DateUtils из material.
String plantedDateForApi(DateTime date) => DateUtils.formatDateForAPI(date);

/// planted_date из ответа → дата для формы; без даты — 1 января planted_year.
DateTime? plantedDateFromApi(String? plantedDate, int? plantedYear) {
  final date = plantedDate == null ? null : DateTime.tryParse(plantedDate);
  if (date != null) return date;
  return plantedYear != null && plantedYear > 0 ? DateTime(plantedYear) : null;
}

class DateUtils {
  // Format date to display format
  static String formatDate(DateTime date) {
    return DateFormat('dd.MM.yyyy').format(date);
  }

  // Format date with time. Ровно полночь — дата без времени: так приходят
  // поля-даты API («2026-11-28»), «00:00» у них было бы ложным временем.
  static String formatDateTime(DateTime date) {
    final midnight = date.hour == 0 &&
        date.minute == 0 &&
        date.second == 0 &&
        date.millisecond == 0;
    return DateFormat(midnight ? 'dd.MM.yyyy' : 'dd.MM.yyyy HH:mm')
        .format(date);
  }

  // Format date for API
  static String formatDateForAPI(DateTime date) {
    return DateFormat('yyyy-MM-dd').format(date);
  }

  // Get months list
  static List<String> getMonthsList() {
    return [
      'Yanvar', 'Fevral', 'Mart', 'Aprel', 'May', 'Iyun',
      'Iyul', 'Avgust', 'Sentabr', 'Oktabr', 'Noyabr', 'Dekabr'
    ];
  }

  // Get month name by number
  static String getMonthName(int month) {
    List<String> months = getMonthsList();
    if (month >= 1 && month <= 12) {
      return months[month - 1];
    }
    return '';
  }
} 