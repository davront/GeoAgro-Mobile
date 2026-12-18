class ApiResponse {
  final int statusCode;
  final dynamic data;

  /// Исключение, если ответа сервера не было (см. ApiService.post) —
  /// чтобы отличить «запрос не дошёл» от ответа 500.
  final Object? error;

  ApiResponse({
    required this.statusCode,
    required this.data,
    this.error,
  });
}