import 'package:agro_employee_public/design_system/theme/app_theme.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const light = AdaptiveColors.light;
  const dark = AdaptiveColors.dark;

  test('lerp(light, dark, 0.5) даёт промежуточный цвет', () {
    final mid = light.lerp(dark, 0.5);
    expect(mid.background,
        Color.lerp(AppColors.lightBackground, AppColors.darkBackground, 0.5));
    expect(mid.background, isNot(light.background));
    expect(mid.background, isNot(dark.background));
    expect(mid.accent, Color.lerp(light.accent, dark.accent, 0.5));
    expect(light.lerp(dark, 0).textPrimary, light.textPrimary);
    expect(light.lerp(dark, 1).textPrimary, dark.textPrimary);
  });

  // AppTypography берёт .sp, поэтому тема собирается внутри ScreenUtilInit.
  late AdaptiveColors c;
  Widget app(ThemeData Function() theme) => ScreenUtilInit(
        builder: (_, __) => MaterialApp(
          theme: theme(),
          themeAnimationDuration: const Duration(milliseconds: 200),
          themeAnimationCurve: Curves.linear,
          home: Builder(builder: (context) {
            c = context.colors;
            return const SizedBox();
          }),
        ),
      );

  Future<AdaptiveColors> pump(
      WidgetTester tester, ThemeData Function() theme) async {
    await tester.pumpWidget(app(theme));
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('context.colors в светлой и тёмной теме', (tester) async {
    final l = await pump(tester, () => AppTheme.light);
    expect(l.isDark, isFalse);
    expect(l.background, AppColors.lightBackground);
    expect(l.accent, AppColors.accentGreenDark);

    final d = await pump(tester, () => AppTheme.dark);
    expect(d.isDark, isTrue);
    expect(d.background, AppColors.darkBackground);
    expect(d.accent, AppColors.tintDark);
  });

  testWidgets('без расширения в теме — assert в debug', (tester) async {
    await tester.pumpWidget(app(() => ThemeData(brightness: Brightness.dark)));
    expect(tester.takeException(), isAssertionError);
  });

  testWidgets('во время смены темы context.colors перетекает', (tester) async {
    await pump(tester, () => AppTheme.light);
    await tester.pumpWidget(app(() => AppTheme.dark));
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.background, isNot(AppColors.lightBackground));
    expect(c.background, isNot(AppColors.darkBackground));
    await tester.pumpAndSettle();
    expect(c.background, AppColors.darkBackground);
  });
}
