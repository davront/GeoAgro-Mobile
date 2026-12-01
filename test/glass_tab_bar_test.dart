import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';

import 'package:agro_employee_public/design_system/components/glass.dart';

const _labels = ['Uy', 'Vazifalar', 'Fermerlar', 'Profil'];

/// Таб-бар с родителем, который принимает выбор, как HomePage.
Future<List<int>> _pump(WidgetTester tester,
    {bool reduceMotion = false}) async {
  final picks = <int>[];
  var selected = 0;
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(extensions: const [AdaptiveColors.light]),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            bottomNavigationBar: GlassTabBar(
              destinations: [
                for (final l in _labels)
                  NavigationDestination(
                      icon: const Icon(Icons.circle), label: l),
              ],
              selectedIndex: selected,
              onSelected: (i) {
                picks.add(i);
                setState(() => selected = i);
              },
            ),
          ),
        ),
      ),
    ),
  );
  return picks;
}

/// Удержание на первой вкладке, затем ведём палец к четвёртой.
/// Возвращает число кадров до покоя после отпускания.
Future<int> _holdAndDrag(WidgetTester tester) async {
  final g = await tester.startGesture(tester.getCenter(find.text('Uy')));
  await tester.pump(const Duration(milliseconds: 200));
  final to = tester.getCenter(find.text('Profil'));
  for (var i = 1; i <= 10; i++) {
    final from = tester.getCenter(find.text('Uy'));
    await g.moveTo(Offset.lerp(from, to, i / 10)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  return tester.pumpAndSettle();
}

void main() {
  testWidgets('тап выбирает вкладку', (tester) async {
    final handle = tester.ensureSemantics();
    final picks = await _pump(tester);
    await tester.tap(find.text('Fermerlar'));
    await tester.pumpAndSettle();
    expect(picks, [2]);
    expect(tester.getSemantics(find.bySemanticsLabel('Fermerlar')),
        isSemantics(isSelected: true, isButton: true));
    expect(tester.getSemantics(find.bySemanticsLabel('Uy')),
        isSemantics(isSelected: false, isButton: true));
    handle.dispose();
  });

  testWidgets('удержание и перетаскивание с 0 на 3 выбирает 3', (tester) async {
    final picks = await _pump(tester);
    // Линза садится пружиной — несколько кадров.
    expect(await _holdAndDrag(tester), greaterThan(1));
    expect(picks, [3]);
  });

  testWidgets('без анимаций перетаскивание выбирает вкладку под пальцем',
      (tester) async {
    final picks = await _pump(tester, reduceMotion: true);
    // Пружин нет: всё встаёт за один кадр.
    expect(await _holdAndDrag(tester), 1);
    expect(picks, [3]);
  });

  testWidgets('медленный тап по выбранной вкладке вызывает onSelected',
      (tester) async {
    final picks = await _pump(tester);
    final g = await tester.startGesture(tester.getCenter(find.text('Uy')));
    await tester.pump(const Duration(milliseconds: 300));
    await g.up();
    await tester.pumpAndSettle();
    expect(picks, [0]);
  });

  testWidgets('почти вертикальный свайп не поднимает линзу', (tester) async {
    final picks = await _pump(tester);
    final start = tester.getCenter(find.text('Uy'));
    final g = await tester.startGesture(start);
    for (var i = 1; i <= 6; i++) {
      await g.moveTo(start + Offset(2.0 * i, -5.0 * i));
      await tester.pump(const Duration(milliseconds: 16));
    }
    // Далее палец уходит вправо, но жест уже признан вертикальным.
    await g.moveTo(tester.getCenter(find.text('Profil')));
    await tester.pump(const Duration(milliseconds: 16));
    await g.up();
    await tester.pumpAndSettle();
    expect(picks, isEmpty);
  });

  testWidgets('дрожание пальца при тапе (5 вправо, 8 вниз) — всё равно тап',
      (tester) async {
    final picks = await _pump(tester);
    final start = tester.getCenter(find.text('Fermerlar'));
    final g = await tester.startGesture(start);
    await g.moveTo(start + const Offset(5, 8));
    await tester.pump(const Duration(milliseconds: 16));
    await g.up();
    await tester.pumpAndSettle();
    expect(picks, [2]);
  });

  testWidgets('подписи на textScale 1.3 не слипаются', (tester) async {
    // Как в home_page.dart: пять вкладок.
    const labels = ['Uy', 'Vazifalar', 'Fermerlar', 'Statistika', 'Profil'];
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [AdaptiveColors.light]),
        home: MediaQuery(
          data: const MediaQueryData(
              size: Size(360, 640), textScaler: TextScaler.linear(1.3)),
          child: Scaffold(
            bottomNavigationBar: GlassTabBar(
              destinations: [
                for (final l in labels)
                  NavigationDestination(
                      icon: const Icon(Icons.circle), label: l),
              ],
              selectedIndex: 0,
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    final rects = [
      for (final l in labels)
        tester.getRect(find.text(l)),
    ];
    for (var i = 1; i < rects.length; i++) {
      expect(rects[i].left - rects[i - 1].right, greaterThanOrEqualTo(4));
    }
  });
}
