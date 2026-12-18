import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:agro_employee_public/design_system/theme/app_theme.dart';

import 'package:agro_employee_public/src/feature/home/view/widgets/home_status_tabs.dart';

/// Состояние вкладки: число нажатий. Должно пережить уход на соседнюю.
class _Counter extends StatefulWidget {
  final String name;
  const _Counter(this.name);

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var taps = 0;

  @override
  Widget build(BuildContext context) => Center(
        child: TextButton(
          onPressed: () => setState(() => taps++),
          child: Text('${widget.name} $taps'),
        ),
      );
}

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ScreenUtilInit(
      builder: (_, __) => MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: HomeStatusTabs(tabs: [
            ('Hammasi', _Counter('all')),
            ('Körib', _Counter('pending')),
            ('Tasdiq', _Counter('approved')),
            ('Rad', _Counter('rejected')),
          ]),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('swipe left opens the next tab', (tester) async {
    await _pump(tester);
    expect(find.text('all 0'), findsOneWidget);

    await tester.fling(find.text('all 0'), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();

    expect(find.text('pending 0'), findsOneWidget);
    expect(find.text('all 0'), findsNothing);
  });

  testWidgets('tap on a segment opens its tab', (tester) async {
    await _pump(tester);

    await tester.tap(find.text('Rad'));
    await tester.pumpAndSettle();

    expect(find.text('rejected 0'), findsOneWidget);
  });

  testWidgets('tab keeps its state after visiting another', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('all 0'));
    await tester.pump();

    await tester.tap(find.text('Rad'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hammasi'));
    await tester.pumpAndSettle();

    expect(find.text('all 1'), findsOneWidget);
  });
}
