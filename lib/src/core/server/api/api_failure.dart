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
}
