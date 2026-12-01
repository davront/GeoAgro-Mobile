import 'package:agro_employee_public/src/core/utils/uz_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const apostrophes = ["'", '‘', '`', 'ʻ', '’'];

  group('toNewUzLatin', () {
    test('регистр', () {
      expect(toNewUzLatin("O'zbekiston"), 'Özbekiston');
      expect(toNewUzLatin("o'zbek"), 'özbek');
      expect(toNewUzLatin("G'alla"), 'Ğalla');
      expect(toNewUzLatin("O'G'IL"), 'ÖĞIL');
      expect(toNewUzLatin('Shartnoma'), 'Şartnoma');
      expect(toNewUzLatin('SHARTNOMA'), 'ŞARTNOMA');
      expect(toNewUzLatin('Chiqish'), 'Çiqiş');
      expect(toNewUzLatin('CHIQISH'), 'ÇIQIŞ');
      expect(toNewUzLatin(''), '');
    });

    test('все варианты апострофа', () {
      for (final a in apostrophes) {
        expect(toNewUzLatin('o${a}g${a}li'), 'öğli', reason: a);
        expect(toNewUzLatin('Bog$a'), 'Boğ', reason: a);
        expect(toNewUzLatin('Xo${a}raki'), 'Xöraki', reason: a);
        expect(toNewUzLatin('ma${a}no'), 'maʼno', reason: a);
      }
    });

    test('тутук', () {
      expect(toNewUzLatin("ma'no"), 'maʼno');
      expect(toNewUzLatin("she'r"), 'şeʼr');
      expect(toNewUzLatin("e'lon"), 'eʼlon');
      expect(toNewUzLatin("san'at"), 'sanʼat');
      expect(toNewUzLatin("Ba'zi"), 'Baʼzi');
      expect(toNewUzLatin('maʼno'), 'maʼno');
    });

    test('ng остаётся двумя буквами', () {
      expect(toNewUzLatin('Tong'), 'Tong');
      expect(toNewUzLatin('Namangan'), 'Namangan');
      expect(toNewUzLatin('ingliz tili'), 'ingliz tili');
    });

    test("s'h не трогаем", () {
      for (final a in apostrophes) {
        expect(toNewUzLatin('Is${a}hoq'), 'Is${a}hoq', reason: a);
      }
    });

    test('кавычки вокруг слова — не апостроф', () {
      expect(toNewUzLatin("'Saqlash' tugmasini bosing"),
          "'Saqlaş' tugmasini bosing");
      expect(toNewUzLatin("'Foto'"), "'Foto'");
      expect(toNewUzLatin("'Belgilang'"), "'Belgilang'");
    });

    test('английские и технические токены', () {
      expect(toNewUzLatin('INN'), 'INN');
      expect(toNewUzLatin('GPS'), 'GPS');
      expect(toNewUzLatin('PDF'), 'PDF');
      expect(toNewUzLatin('@geoagro_bot'), '@geoagro_bot');
      expect(toNewUzLatin('https://api.geoagro.uz/api/refresh/'),
          'https://api.geoagro.uz/api/refresh/');
      expect(toNewUzLatin('Shartnoma fayli (PDF)'), 'Şartnoma fayli (PDF)');
      expect(toNewUzLatin('Taklif va shikoyatlar uchun @geoagro_bot'),
          'Taklif va şikoyatlar uçun @geoagro_bot');
      expect(toNewUzLatin('INN 9 ta raqamdan iborat bo‘lishi kerak'),
          'INN 9 ta raqamdan iborat bölişi kerak');
      expect(toNewUzLatin('GPS yoqilganligini tekshiring'),
          'GPS yoqilganligini tekşiring');
    });
  });

  group('uzSearchKey', () {
    test('старый и новый алфавит дают один ключ', () {
      final key = uzSearchKey('Özbekiston');
      expect(key, 'ozbekiston');
      for (final a in apostrophes) {
        expect(uzSearchKey('O${a}zbekiston'), key, reason: a);
        expect(uzSearchKey('O${a}ZBEKISTON'), key, reason: a);
      }
      expect(uzSearchKey('oʼzbekiston'), key);
      expect(uzSearchKey('SHARTNOMA'), uzSearchKey('Şartnoma'));
      expect(uzSearchKey('Chorvachilik'), uzSearchKey('Çorvaçilik'));
      expect(uzSearchKey("Bog'"), uzSearchKey('Boğ'));
      expect(uzSearchKey("Farg'ona"), 'fargona');
    });

    test('тутук и комбинирующие знаки', () {
      expect(uzSearchKey("ma'no"), 'mano');
      expect(uzSearchKey('ma‘no'), 'mano');
      expect(uzSearchKey('MAʼNO'), 'mano');
      expect(uzSearchKey('o\u0308zbek'), uzSearchKey('özbek'));
      expect(uzSearchKey('s\u0327ahar'), uzSearchKey('Shahar'));
      expect(uzSearchKey('şahar'), uzSearchKey('Shahar'));
    });

    test("ng, s'h и технические токены", () {
      expect(uzSearchKey('Tong'), 'tong');
      expect(uzSearchKey("Is'hoq"), uzSearchKey('Isʼhoq'));
      expect(uzSearchKey('INN'), 'inn');
      expect(uzSearchKey('@geoagro_bot'), '@geoagro_bot');
    });

    test('поиск по contains', () {
      final data = uzSearchKey("To'xtamurodov G'ayrat");
      expect(data.contains(uzSearchKey('töxta')), isTrue);
      expect(data.contains(uzSearchKey('ĞAYRAT')), isTrue);
      expect(data.contains(uzSearchKey("g‘ayrat")), isTrue);
    });

    test('префикс при наборе в любом алфавите', () {
      for (final name in ['Shaftoli', 'Şaftoli']) {
        final key = uzSearchKey(name);
        for (final q in ['s', 'sh', 'ş', 'Şa', 'shaf']) {
          expect(key.startsWith(uzSearchKey(q)), isTrue, reason: '$name/$q');
        }
      }
      for (final name in ["O'rik", 'Örik', 'Ğalla', "G'alla"]) {
        final key = uzSearchKey(name);
        final q = uzSearchKey(name.substring(0, 1));
        expect(key.startsWith(q), isTrue, reason: name);
      }
      expect(uzSearchKey('Çigit').startsWith(uzSearchKey('c')), isTrue);
      expect(uzSearchKey("o'").isNotEmpty, isTrue);
    });
  });
}
