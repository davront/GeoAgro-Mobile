import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:agro_employee_public/design_system/theme/app_theme.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/core/server/api/api.dart';
import 'package:agro_employee_public/src/core/server/api/api_failure.dart';
import 'package:agro_employee_public/src/core/utils/check_before_open.dart';

/// Экран объекта открывается только с данными; иначе остаёмся и видим
/// баннер с причиной. Повторный тап, пока идёт проверка, второй запрос
/// не шлёт.
void main() {
  late BuildContext ctx;

  Future<void> pumpApp(WidgetTester tester) async {
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => Scaffold(body: Builder(builder: (c) {
          ctx = c;
          return const SizedBox();
        })),
      ),
      GoRoute(path: '/obj', builder: (_, __) => const Text('obj')),
    ]);
    // AppSnackBar берёт .sp из AppTypography.
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) =>
          MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ));
  }

  /// Ответ бэка без данных: код и текст — как их оставляет ApiService.get.
  Future<Object?> Function() failWith(int status, [String? message]) =>
      () async {
        ApiService.lastFailure = ApiFailure(status, message);
        return null;
      };

  Future<void> expectBanner(WidgetTester tester, Future<Object?> Function() load,
      String text,
      {String? noAccessText, String? notFoundText}) async {
    final ok = checkBeforeOpen(ctx, load,
        noAccessText: noAccessText, notFoundText: notFoundText);
    await tester.pumpAndSettle();
    expect(await ok, isFalse);
    expect(find.text(text), findsOneWidget);
  }

  testWidgets('pushIfLoaded: нет данных — баннер, есть — экран',
      (tester) async {
    await pumpApp(tester);
    var calls = 0;
    Completer<Object?> next = Completer();
    Future<Object?> load() {
      calls++;
      return next.future;
    }

    pushIfLoaded<void>(ctx, '/obj', load);
    pushIfLoaded<void>(ctx, '/obj', load); // двойной тап
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    next.complete(null);
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('obj'), findsNothing);
    expect(find.text(AppStrings.networkError), findsOneWidget);

    // Исключение в load — проверка не залипает, следующий тап работает.
    pushIfLoaded<void>(ctx, '/obj', () => throw StateError('x'));
    await tester.pumpAndSettle();
    next = Completer()..complete('{}');
    pushIfLoaded<void>(ctx, '/obj', load);
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('obj'), findsOneWidget);
  });

  testWidgets('checkBeforeOpen: текст причины', (tester) async {
    await pumpApp(tester);
    await expectBanner(tester, failWith(403), AppStrings.noAccess);
    await expectBanner(tester, failWith(404), 'Fermer yöq',
        noAccessText: 'Fermer yöq');
    // notFoundText — только на 404.
    await expectBanner(tester, failWith(404), 'Vazifa yöq',
        notFoundText: 'Vazifa yöq');
    await expectBanner(tester, failWith(403), AppStrings.noAccess,
        notFoundText: 'Vazifa yöq');
    await expectBanner(tester, failWith(500), AppStrings.serverError);
    // Текст бэка важнее своего.
    await expectBanner(tester, failWith(403, 'Boşqa tuman'), 'Boşqa tuman');
  });

  testWidgets('checkBeforeOpen: таймаут — ошибка сети', (tester) async {
    await pumpApp(tester);
    final ok = checkBeforeOpen(ctx, () => Completer<Object?>().future);
    await tester.pump(checkBeforeOpenTimeout + const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(await ok, isFalse);
    expect(find.text(AppStrings.networkError), findsOneWidget);
  });
}
