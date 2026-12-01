import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:agro_employee_public/src/core/server/interceptors/token_interceptor.dart';

String _jwt(Object? payload) {
  String part(Object? o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part(payload)}.sig';
}

void main() {
  final now = DateTime.utc(2026, 11, 30, 12);
  final nowSec = now.millisecondsSinceEpoch ~/ 1000;
  bool soon(String t) => TokenInterceptor.expiresSoon(t, now: now);

  test('exp в прошлом или через <30 с — обновлять заранее', () {
    expect(soon(_jwt({'exp': nowSec - 1})), isTrue);
    expect(soon(_jwt({'exp': nowSec + 10})), isTrue);
  });

  test('exp через час — не трогаем', () {
    expect(soon(_jwt({'exp': nowSec + 3600})), isFalse);
  });

  test('не JWT или без exp — false, дальше обычный путь 401', () {
    expect(soon('abc'), isFalse);
    expect(soon(_jwt({'user_id': 1})), isFalse);
    expect(soon('a.!!!.c'), isFalse);
  });
}
