// Узбекская латиница: перевод на алфавит O'RQ-1184 (oʻ→ö, gʻ→ğ, sh→ş, ch→ç)
// и ключ для поиска, одинаковый для старого и нового написания.

// Апострофы, которыми пишут oʻ/gʻ: ' ‘ ` ʻ ’ — все равноправны.
const _apos = "['‘`ʻ’]";
const _tutuk = 'ʼ'; // U+02BC, остаётся в новом алфавите: maʼno, şeʼr

// URL, email и @-хэндлы не трогаем (https://…/refresh/, @geoagro_bot).
final _protected = RegExp(r'(?:https?://|www\.)\S+|\S+@\S+|@\w+');
final _o = RegExp('([oO])$_apos(?=\\p{L})', unicode: true);
// gʻ перед буквой либо в конце слова после гласной: bogʻ, togʻ.
// После согласной это закрывающая кавычка: 'Belgilang'.
final _g = RegExp('([gG])$_apos(?=\\p{L})|(?<=[aeiouAEIOUöÖ])([gG])$_apos',
    unicode: true);
final _tutukAfterVowel = RegExp('(?<=[aeiuAEIU])$_apos(?=\\p{L})', unicode: true);
// sanʼat, masʼul. g здесь нет — это ğ; sʼh не трогается (h не гласная).
final _tutukAfterConsonant =
    RegExp('(?<=[bcdfhjklmnpqrstvxyzBCDFHJKLMNPQRSTVXYZ])$_apos(?=[aeiouAEIOU])');
final _digraph = RegExp('([sScC])[hH]');
final _anyApos = RegExp("['‘`ʻ’ʼ]");

/// Переводит узбекский текст в новый латинский алфавит.
/// Применять только к узбекскому тексту: английские слова с sh/ch
/// (Push, refresh) функция не отличает — кроме URL/email/@-хэндлов.
String toNewUzLatin(String s) =>
    s.splitMapJoin(_protected, onMatch: (m) => m[0]!, onNonMatch: _convert);

String _convert(String s) => s
    .replaceAllMapped(_o, (m) => m[1] == 'O' ? 'Ö' : 'ö')
    .replaceAllMapped(_g, (m) => (m[1] ?? m[2]) == 'G' ? 'Ğ' : 'ğ')
    .replaceAll(_tutukAfterVowel, _tutuk)
    .replaceAll(_tutukAfterConsonant, _tutuk)
    .replaceAllMapped(_digraph, (m) => const {
          's': 'ş',
          'S': 'Ş',
          'c': 'ç',
          'C': 'Ç',
        }[m[1]]!);

// Комбинирующие бреве и умляут (ğ ö буквой + знаком). Седиль — ниже.
final _combining = RegExp('[\u0306\u0308]');

/// Ключ для поиска: lower-case, старый и новый алфавит и любой апостроф
/// дают одно и то же. Канон — старое написание без апострофов
/// (ş→sh, ç→ch, ö→o, ğ→g): тогда префиксы совпадают в обоих алфавитах,
/// «s» находит и «Shaftoli», и «Şaftoli». Сравнивать
/// `uzSearchKey(a).contains(uzSearchKey(q))`.
String uzSearchKey(String s) => s
    .toLowerCase()
    .replaceAll(_combining, '')
    .replaceAll('\u0327', 'h') // s/c + седиль = ş/ç → sh/ch
    .replaceAll(_anyApos, '')
    .replaceAll('ö', 'o')
    .replaceAll('ğ', 'g')
    .replaceAll('ş', 'sh')
    .replaceAll('ç', 'ch');
