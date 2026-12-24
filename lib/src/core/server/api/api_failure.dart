import '../../utils/dio_error_utils.dart';

/// Последний неуспешный ответ [ApiService.get] / [ApiService.delete]:
/// код и текст для людей. Эти методы на ошибку отдают null — без этого
/// причина (403, 404, текст бэка) терялась и экран писал общее «xatolik».
class ApiFailure {
  const ApiFailure(this.status, this.message);

  /// HTTP-код; 0 — ответа нет (сеть, таймаут).
  final int status;

  /// Текст бэка для людей ([ApiErrorParser.forPeople]); null — его нет.
  final String? message;

  bool get noAccess => status == 403 || status == 404;

  /// Текст для экрана: бэка, иначе свой по коду 4xx (403 «ruxsat
  /// berilmagan», 404 «topilmadi»). 401, 5xx и сеть — null: там свой текст
  /// у вызывающего. [message] отдельно — чтобы свой текст экрана на 403/404
  /// (checkBeforeOpen) не перебивался общим.
  String? get text =>
      message ??
      (status >= 400 && status < 500 && status != 401
          ? DioErrorUtils.statusText(status)
          : null);
}
