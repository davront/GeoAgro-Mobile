import 'package:flutter/material.dart';

import '../../../core/server/api/orginfo_service.dart';
import '../../../core/tools/uzbek_phone_formatter.dart';
import '../../../core/utils/api_error_parser.dart';
import '../../../core/utils/network_utils.dart';
import '../../../core/utils/sanitization_utils.dart';
import '../../../core/utils/validation_utils.dart';
import '../../../data/model/response/api_response.dart';

/// Правила полей формы фермера — общие для создания и редактирования.
/// Каждое возвращает текст ошибки или null.
abstract final class FarmerValidators {
  /// Коды операторов и городов Узбекистана (первые 2 цифры после +998).
  static bool _knownCode(int c) =>
      (c >= 61 && c <= 79) ||
      const {20, 33, 50, 55, 88, 90, 91, 93, 94, 95, 97, 98, 99}.contains(c);

  /// Название, учредитель, руководитель.
  static String? personOrOrg(String raw, String what) {
    final value = SanitizationUtils.sanitizeInput(raw);
    if (value.isEmpty) return "$what böş bölmasligi kerak";
    if (value.length < 2) {
      return "$what kamida 2 ta belgidan iborat bölişi kerak";
    }
    if (value.length > 100) return "$what 100 ta belgidan oşmasligi kerak";
    if (!ValidationUtils.nameCharsetValidator.hasMatch(value)) {
      return "$what faqat harflar, raqamlar va tinish belgilaridan iborat bölişi kerak";
    }
    return null;
  }

  static String? phone(String raw) {
    // Поле всегда с префиксом +998 (маска) — снимаем ровно его; местный
    // номер сам может начинаться с 998.
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('998')) digits = digits.substring(3);
    if (digits.isEmpty) return "Telefon raqam böş bölmasligi kerak";
    if (digits.length != 9) {
      return "Telefon raqam +998 xx xxx-xx-xx formatida bölişi kerak";
    }
    if (!_knownCode(int.parse(digits.substring(0, 2)))) {
      return "Operator kodi notöğri";
    }
    return null;
  }

  static String? address(String raw) {
    final value = SanitizationUtils.sanitizeInput(raw);
    if (value.isEmpty) return "Manzil böş bölmasligi kerak";
    if (value.length < 5) {
      return "Manzil kamida 5 ta belgidan iborat bölişi kerak";
    }
    if (value.length > 200) return "Manzil 200 ta belgidan oşmasligi kerak";
    if (!ValidationUtils.addressCharsetValidator.hasMatch(value)) {
      return "Manzil faqat harflar, raqamlar va belgilardan iborat bölişi kerak";
    }
    return null;
  }

  static String? inn(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return "INN böş bölmasligi kerak";
    if (!RegExp(r'^\d+$').hasMatch(value)) {
      return "INN faqat raqamlardan iborat bölişi kerak";
    }
    if (value.length != 9) return "INN 9 ta raqamdan iborat bölişi kerak";
    return null;
  }

  static String? establishedYear(String raw, {DateTime? now}) {
    final value = raw.trim();
    if (value.isEmpty) return "Yaratilgan yili böş bölmasligi kerak";
    if (!RegExp(r'^\d{4}$').hasMatch(value)) {
      return "Yaratilgan yili 4 ta raqamdan iborat bölişi kerak";
    }
    final year = int.parse(value);
    final currentYear = (now ?? DateTime.now()).year;
    if (year > currentYear) {
      return "Yaratilgan yili $currentYear yoki undan kiçik bölişi kerak";
    }
    if (year < 1900) {
      return "Yaratilgan yili 1900 yoki undan katta bölişi kerak";
    }
    return null;
  }

  /// Номер с сервера («901234567», «+998901234567») — в виде маски поля:
  /// так же, как его напечатал бы пользователь.
  static String phoneText(String? raw) => UzbekPhoneFormatter()
      .formatEditUpdate(
          TextEditingValue.empty,
          TextEditingValue(
              text: '+998${NetworkUtils.stripCountryCode(raw ?? '')}'))
      .text;

  /// Текст из orginfo.uz — через те же ограничения, что и ввод с клавиатуры:
  /// лишние символы убираем, длину обрезаем.
  static String autofill(String raw, RegExp allowedChar, int maxLength) {
    final kept = raw
        .split('')
        .where(allowedChar.hasMatch)
        .join()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return kept.length > maxLength ? kept.substring(0, maxLength).trim() : kept;
  }
}

/// Общее состояние формы фермера: контроллеры, ошибки полей, автопоиск по
/// INN, разбор ответа 400. Ошибка поля показывается после ухода с поля
/// ([touch]) или первой отправки ([validateAll]); до этого ввод её только
/// снимает.
mixin FarmerFormVm on ChangeNotifier {
  final name = TextEditingController();
  final founderName = TextEditingController();
  final directorName = TextEditingController();
  final phoneNumber = TextEditingController();
  final address = TextEditingController();
  final inn = TextEditingController();
  final establishedYear = TextEditingController();

  bool isOrgInfoLoading = false;

  /// Итог автопоиска по INN — подсказка под полем, не ошибка.
  String? orgInfoError;

  /// Проверяется ли INN (в редактировании он только для чтения).
  bool get validatesInn;

  /// Порядок — как на экране: первая ошибка ищется по нему.
  late final Map<TextEditingController, String? Function(String)> _rules = {
    if (validatesInn) inn: FarmerValidators.inn,
    name: (v) => FarmerValidators.personOrOrg(v, "Taşkilot nomi"),
    establishedYear: (v) => FarmerValidators.establishedYear(v),
    founderName: (v) => FarmerValidators.personOrOrg(v, "Asosçi ismi"),
    directorName: (v) => FarmerValidators.personOrOrg(v, "Rahbar ismi"),
    phoneNumber: FarmerValidators.phone,
    address: FarmerValidators.address,
  };

  final _errors = <TextEditingController, String>{};
  final _lastText = <TextEditingController, String>{};
  final _edited = <TextEditingController>{};
  final _touched = <TextEditingController>{};
  bool _submitted = false;
  bool disposed = false;

  String? get nameError => _errors[name];
  String? get founderNameError => _errors[founderName];
  String? get directorNameError => _errors[directorName];
  String? get phoneNumberError => _errors[phoneNumber];
  String? get addressError => _errors[address];
  String? get innError => _errors[inn];
  String? get establishedYearError => _errors[establishedYear];

  /// Первое поле с ошибкой — к нему прокручивает экран.
  TextEditingController? get firstInvalid {
    for (final c in {inn, ..._rules.keys}) {
      if (_errors[c] != null) return c;
    }
    return null;
  }

  /// Навесить проверку — после того как поля заполнены начальными данными.
  void attachValidation() {
    for (final c in _rules.keys) {
      _lastText[c] = c.text;
      c.addListener(() => _onEdit(c));
    }
  }

  void _onEdit(TextEditingController c) {
    // Слушатель срабатывает и на смену курсора — это не ввод.
    if (disposed || c.text == _lastText[c]) return;
    _lastText[c] = c.text;
    _edited.add(c);
    if (c == inn) orgInfoError = null;
    _check(c, show: _submitted || _touched.contains(c));
    notifyListeners();
  }

  /// Ушли с поля: если в нём что-то меняли (или [force]), ошибку пора
  /// показать.
  void touch(TextEditingController c, {bool force = false}) {
    if (disposed || !(force || _edited.contains(c))) return;
    _touched.add(c);
    _check(c, show: true);
    notifyListeners();
  }

  void _check(TextEditingController c, {required bool show}) {
    final error = _rules[c]?.call(c.text);
    if (error == null) {
      _errors.remove(c);
    } else if (show) {
      _errors[c] = error;
    }
  }

  bool validateAll() {
    _submitted = true;
    // Ошибка сервера по полю без правила (INN в редактировании) не должна
    // блокировать повторную отправку.
    _errors.removeWhere((c, _) => !_rules.containsKey(c));
    for (final c in _rules.keys) {
      _check(c, show: true);
    }
    notifyListeners();
    return _errors.isEmpty;
  }

  /// Запрос в orginfo.uz по INN и автозаполнение там, где источник что-то
  /// вернул. Телефон намеренно не трогаем: orginfo.uz отдаёт номер
  /// организации, а не фермера, и перетёр бы введённый.
  Future<void> lookupOrgInfo() async {
    final innValue = inn.text.trim();
    if (innValue.isEmpty || isOrgInfoLoading) return;

    isOrgInfoLoading = true;
    orgInfoError = null;
    notifyListeners();

    // Пока шёл запрос, INN могли исправить: ответ про старый не применяем.
    bool stale() => disposed || inn.text.trim() != innValue;
    try {
      final result = await OrginfoService.lookupByInn(innValue);
      if (stale()) return;
      if (result == null) {
        orgInfoError = "Bu INN böyiça taşkilot topilmadi";
      } else {
        void fill(TextEditingController c, String? v, RegExp chars, int max) {
          final text = FarmerValidators.autofill(v ?? '', chars, max);
          if (text.isNotEmpty) c.text = text;
        }

        final nameChars = ValidationUtils.nameCharsetFormatter;
        fill(name, result.name, nameChars, 100);
        fill(address, result.address, ValidationUtils.addressCharsetFormatter,
            200);
        fill(founderName, result.founderName, nameChars, 100);
        fill(directorName, result.directorName, nameChars, 100);
      }
    } on OrginfoParseException {
      // Разметка orginfo.uz поменялась либо сайт недоступен.
      if (!stale()) {
        orgInfoError =
            "Avtomatik qidiruv vaqtinça işlamayapti. Maʼlumotlarni qölda kiriting";
      }
    } catch (e) {
      if (!stale()) orgInfoError = "Maʼlumotlarni olişda xatolik yuz berdi";
    } finally {
      isOrgInfoLoading = false;
      notifyListeners();
    }
  }

  TextEditingController? _byApiKey(String key) => switch (key) {
        'inn' => inn,
        'name' => name,
        'established_year' => establishedYear,
        'founder_name' => founderName,
        'director_name' => directorName,
        'phone_number' => phoneNumber,
        'address' => address,
        _ => null,
      };

  /// Сообщение для тоста по неуспешному ответу. Ошибки полей из 400
  /// раскладываются по полям; [innTaken] — текст для ошибки по INN.
  String serverError(ApiResponse response, {String? innTaken}) {
    final data = response.data;
    if (response.statusCode == 400) {
      var any = false;
      for (final MapEntry(:key, value: text)
          in ApiErrorParser.fieldErrors(data).entries) {
        final c = _byApiKey(key);
        if (c == null) continue;
        _errors[c] = c == inn && innTaken != null ? innTaken : text;
        any = true;
      }
      notifyListeners();
      if (any) return "Iltimos, belgilangan maydonlarni tekşiring";
      // Ошибку валидации бэка (дубль INN приходит в non_field_errors)
      // показываем как есть. detail и plain text — нет: там может быть
      // сырой текст исключения.
      final general = data is String
          ? null
          : ApiErrorParser.generalMessage(data,
              order: const ['non_field_errors', '__all__']);
      return general ?? "Yuborilgan maʼlumot notöğri. Maydonlarni tekşiring";
    }
    // Нет сети: ApiService сам кладёт {message: «Internet…»} — он
    // человекочитаемый.
    final message = data is Map && data.length == 1 ? data['message'] : null;
    if (message is String && message.isNotEmpty) return message;
    return "Serverda xatolik yuz berdi. Keyinroq qayta urinib köring";
  }

  @override
  void notifyListeners() {
    if (!disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    disposed = true;
    for (final c in [
      name,
      founderName,
      directorName,
      phoneNumber,
      address,
      inn,
      establishedYear,
    ]) {
      c.dispose();
    }
    super.dispose();
  }
}
