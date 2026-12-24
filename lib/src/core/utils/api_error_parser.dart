import 'dart:convert';

/// Единый парсер тела ошибки от Django REST бэкенда. Раньше свои копии
/// были в detail_vm, edit_vm, task_detail_vm, dio_error_utils,
/// token_interceptor, upload_queue_service, farmer_form_vm — каждая
/// понимала свой неполный набор форматов.
///
/// Известные форматы ответа с ошибкой:
/// - `{"code": "...", "detail": "текст", "fields": {"поле": [...]}}` —
///   целевой формат (docs/backend-requests/2026-12-18-error-codes.md);
///   `code` читается первым
/// - `{"detail": "текст"}` — DRF/simplejwt
/// - `{"error": "текст"}` — плоский
/// - `{"error": {"non_field_errors": [...]}}` — вложенный DRF
/// - `{"error": "{\"non_field_errors\": [...]}"}` — вложенный DRF,
///   но error — JSON-строка, а не объект (сериализация задвоена на бэке)
/// - `{"non_field_errors": [...]}` — верхнеуровневый DRF ValidationError
/// - `{"__all__": [...]}` — Django ModelForm-style
/// - `{"message": "текст"}`
/// - `{"subsidies": [...]}` — специфичная для create-формы ошибка
/// - `{"field_name": ["ошибка"]}` — построчная ошибка конкретного поля
/// - `["текст"]` — DRF ValidationError со списком
/// - просто строка (plain text, не JSON); HTML-страница — не текст
class ApiErrorParser {
  ApiErrorParser._();

  static const String fallbackMessage = "Xatolik yuz berdi";

  /// Ключи, не являющиеся именем поля модели — общие/служебные обёртки.
  static const _serviceKeys = {
    'code',
    'detail',
    'fields',
    'error',
    'message',
    'non_field_errors',
    '__all__',
  };

  /// Машинный код ошибки (`update_required`, `forbidden`, …) или null —
  /// бэк пока его не присылает, поэтому решения по коду всегда с
  /// запасным вариантом по статусу/тексту.
  static String? code(dynamic data) {
    final value = _asMap(data)?['code'];
    return value is String && value.isNotEmpty ? value : null;
  }

  /// Порядок общих ключей, когда в теле их несколько. Каждое место
  /// сохраняет свой прежний порядок, чтобы тексты на экране не поменялись.
  /// detail в [legacyOrder] последний: старый парсер форм брал его только
  /// в общем цикле по полям.
  static const legacyOrder = [
    'subsidies',
    'message',
    '__all__',
    'non_field_errors',
    'error',
    'detail',
  ];
  static const detailFirst = [
    'detail',
    'message',
    'error',
    '__all__',
    'non_field_errors',
  ];
  static const messageFirst = [
    'message',
    'detail',
    'error',
    '__all__',
    'non_field_errors',
  ];

  /// Первое человекочитаемое сообщение, либо [fallback]/[fallbackMessage].
  static String parse(dynamic data, {String? fallback}) =>
      message(data) ?? fallback ?? fallbackMessage;

  /// Как [parse], но null, если формат не распознан.
  static String? message(dynamic data, {List<String> order = legacyOrder}) =>
      _message(data, order, withFields: true);

  /// Общее сообщение без ошибок отдельных полей — для мест, где ошибки
  /// полей показывают по-своему (см. [fieldErrors]) или где они могут
  /// повторять ввод пользователя.
  static String? generalMessage(dynamic data,
          {List<String> order = legacyOrder}) =>
      _message(data, order, withFields: false);

  /// Текст ответа, написанный для людей: общее сообщение без ошибок полей,
  /// без стандартных английских текстов DRF («No Farmer matches the given
  /// query.», «Not found.», «You do not have permission…»). null — показывать
  /// нечего, берём свой текст.
  static String? forPeople(dynamic data) {
    final m = generalMessage(data, order: detailFirst)?.trim();
    if (m == null || m.isEmpty) return null;
    const drfDefaults = [
      'matches the given query',
      'Not found',
      'You do not have permission',
      'Authentication credentials were not provided',
      // simplejwt — про токен, не для людей.
      'Given token not valid',
      'Token is invalid or expired',
      'Method "',
    ];
    if (drfDefaults.any(m.contains)) return null;
    return m;
  }

  /// Ошибки по полям: имя поля → первый текст, в порядке ответа.
  /// `fields` целевого формата, иначе вложенные в `error`, иначе
  /// верхнеуровневые ключи кроме служебных.
  static Map<String, String> fieldErrors(dynamic data) {
    final map = _asMap(data);
    if (map == null) return const {};
    final fields = _asMap(map['fields']);
    if (fields != null) return _textsOf(fields, const {});
    final nested = _asMap(map['error']);
    if (nested != null) {
      final inner = fieldErrors(nested);
      if (inner.isNotEmpty) return inner;
    }
    return _textsOf(map, _serviceKeys);
  }

  /// Имя поля модели, к которому относится ошибка — для подсветки инпута.
  /// null, если ошибка общая. В старом формате верхнеуровневый
  /// `subsidies` не поле: у create-формы для него отдельный текст.
  static String? parseFieldName(dynamic data) {
    final legacy = _asMap(_asMap(data)?['fields']) == null;
    for (final key in fieldErrors(data).keys) {
      if (legacy && key == 'subsidies') continue;
      return key;
    }
    return null;
  }

  static String? _message(dynamic data, List<String> order,
      {required bool withFields}) {
    if (data is String) {
      final decoded = _tryDecode(data);
      if (decoded != null) {
        return _message(decoded, order, withFields: withFields);
      }
      // Не JSON — сама строка и есть сообщение, если это не HTML-страница.
      final text = data.trim();
      return text.isEmpty || text.startsWith('<') ? null : text;
    }
    if (data is List) return _text(data);
    final map = _asMap(data);
    if (map == null) return null;

    if (map['code'] is String) {
      final detail = _text(map['detail']);
      if (detail != null) return detail;
    }
    for (final key in order) {
      final text = key == 'error' ? _fromError(map['error']) : _text(map[key]);
      if (text != null) return text;
    }
    if (!withFields) return null;
    final fields = fieldErrors(map);
    return fields.isEmpty ? null : fields.values.first;
  }

  /// error может быть текстом, объектом или JSON-строкой с вложенной
  /// структурой (сериализация задвоена на бэке).
  static String? _fromError(dynamic error) {
    final nested = _asMap(error);
    if (nested != null) {
      final text = message(nested);
      if (text != null) return text;
    }
    return _text(error);
  }

  static Map<String, String> _textsOf(
      Map<String, dynamic> map, Set<String> skip) {
    final out = <String, String>{};
    for (final MapEntry(:key, :value) in map.entries) {
      if (skip.contains(key)) continue;
      final text = _text(value);
      if (text != null) out[key] = text;
    }
    return out;
  }

  /// Текст из строки или первого элемента списка (DRF ErrorDetail может
  /// прийти как `{"string": "..."}`). Прочие элементы списка — null.
  static String? _text(dynamic value) {
    if (value is List) {
      if (value.isEmpty) return null;
      // Только строка или ErrorDetail — не сырой `{area: [required]}`.
      final first = value.first;
      return _text(first is Map
          ? first['string']
          : first is String
              ? first
              : null);
    }
    if (value is String) {
      final text = value.trim();
      return text.isEmpty ? null : text;
    }
    return null;
  }

  /// Map с ключами-строками; JSON-строка с объектом тоже подходит.
  static Map<String, dynamic>? _asMap(dynamic value) {
    if (value is String) value = _tryDecode(value);
    if (value is! Map) return null;
    return value.map((k, v) => MapEntry(k.toString(), v));
  }

  static dynamic _tryDecode(String raw) {
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }
}
