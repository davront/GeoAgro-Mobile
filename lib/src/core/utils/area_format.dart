import 'package:intl/intl.dart';

/// Площадь для показа на всех экранах: «1 325,6 ga», «12,45 ga», «12 ga».
/// Разряды и «ga» — через неразрывный пробел: строка не рвётся внутри.
String formatHectares(num v) => '${_amount.format(v)} ga';

final _whole = NumberFormat('#,##0', 'uz');
final _oneDecimal = NumberFormat('#,##0.#', 'uz');
final _amount = NumberFormat('#,##0.##', 'uz');

/// Длина на карте, до метра: «1 235 m». Пробелы неразрывные, как в «ga».
String formatMeters(num v) => '${_whole.format(v)} m';

/// Лимит расстояния: «1 km», «0,5 km».
String formatKm(num v) => '${_oneDecimal.format(v)} km';

/// Суммы и объёмы: «1 234 567,5». Сервер шлёт и числа, и строки;
/// пусто или не число — «—».
String formatAmount(Object? v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}'.trim());
  return n == null ? '—' : _amount.format(n);
}
