class ValidationUtils {
  // Буквы: латиница с ö ğ ş ç нового алфавита, кириллица и узбекская
  // кириллица (ў қ ғ ҳ), плюс цифры. Единый источник для всех полей ввода.
  static const String _letters = "a-zA-ZöÖğĞşŞçÇа-яА-ЯёЁўЎқҚғҒҳҲ0-9";

  /// Буквы, цифры, пробел, кавычки/апострофы (включая backtick — так
  /// orginfo.uz кодирует oʻ/gʻ), слэш, дефис и . , & № ( ) — они есть в
  /// названиях с orginfo.uz («A.B. Karimov», «Ali & Vali»). Поля названия/ФИО
  /// (Tashkilot nomi, Asoschi, Rahbar): InputFormatter и валидаторы VM
  /// берут его отсюда, чтобы совпадать.
  static const String nameCharsetPattern =
      "$_letters\\s'\"`‘’“”«»ʻʼ/.,&№()\\-";

  /// Для полей адреса: то же без «&», плюс двоеточие.
  static const String addressCharsetPattern =
      "$_letters\\s'\"`‘’“”«»ʻʼ/,.№():\\-";

  /// Комментарии: буквы, цифры, пробелы и переводы строк,
  /// . , ! ? : ; - ( ) № % /, кавычка " и апострофы ' ʻ ʼ ‘ ’ `
  /// («50% hosil», «3/4»). Остальное (< > { } [ ] | \ & $ # @ * ^ ~ =)
  /// отсекается.
  static const String commentCharsetPattern =
      "$_letters\\s.,!?:;\\-'\"`‘’ʻʼ()№%/";

  /// Готовый RegExp для InputFormatter.allow (без якорей ^/$).
  static final RegExp nameCharsetFormatter = RegExp("[$nameCharsetPattern]");
  static final RegExp addressCharsetFormatter =
      RegExp("[$addressCharsetPattern]");
  static final RegExp commentCharsetFormatter =
      RegExp("[$commentCharsetPattern]");

  /// Готовый RegExp для валидации всей строки (с якорями).
  static final RegExp nameCharsetValidator =
      RegExp("^[$nameCharsetPattern]+\$");
  static final RegExp addressCharsetValidator =
      RegExp("^[$addressCharsetPattern]+\$");
}
