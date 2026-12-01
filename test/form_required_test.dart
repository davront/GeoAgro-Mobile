import 'package:agro_employee_public/design_system/components/controls.dart';
import 'package:agro_employee_public/design_system/theme/app_theme.dart';
import 'package:agro_employee_public/src/core/utils/validation_utils.dart';
import 'package:agro_employee_public/src/core/widgets/year_wheel_picker.dart';
import 'package:agro_employee_public/src/feature/detail_page/view/widgets/detail_text_fild_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => ScreenUtilInit(
    builder: (_, __) => MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: Column(children: [child]))));

void main() {
  test('comment keeps % and /, still drops < >', () {
    final f = FilteringTextInputFormatter.allow(
        ValidationUtils.commentCharsetFormatter);
    String type(String s) => f
        .formatEditUpdate(
            TextEditingValue.empty,
            TextEditingValue(
                text: s, selection: TextSelection.collapsed(offset: s.length)))
        .text;
    expect(type('50% hosil, 3/4'), '50% hosil, 3/4');
    expect(type('<b>x</b>'), 'bx/b');
  });

  testWidgets('required: «*» visible, TalkBack hears «majburiy»',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(CustomTextFieldWithLabel(
      label: 'Yer turi',
      controller: TextEditingController(),
      onTextChanged: (_) {},
      hintText: '0',
      required: true,
    )));
    expect(find.textContaining('*', findRichText: true), findsOneWidget);
    expect(
        find.bySemanticsLabel(RegExp(r'Yer turi, majburiy')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('YearWheelPicker shows errorText and required label',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(YearWheelPicker(
      label: 'Yil',
      onYearSelected: (_) {},
      errorText: 'Yilni tanlang!',
      required: true,
    )));
    expect(find.text('Yilni tanlang!'), findsOneWidget);
    expect(find.bySemanticsLabel('Yil, majburiy'), findsOneWidget);
    expect(
        tester
            .getSemantics(find.bySemanticsLabel('Yil, majburiy'))
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isTrue);
    handle.dispose();
  });

  testWidgets('segment reads «label, segment» and stays tappable',
      (tester) async {
    final handle = tester.ensureSemantics();
    int? picked;
    await tester.pumpWidget(_app(AppSegmentedControl<int>(
      segments: const {1: 'Boğ', 2: 'Uzumzor'},
      selected: null,
      onChanged: (v) => picked = v,
      semanticLabel: 'Plantatsiya turi',
    )));
    final node = find.bySemanticsLabel('Plantatsiya turi, Uzumzor');
    expect(node, findsOneWidget);
    expect(
        tester
            .getSemantics(node)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isTrue);
    await tester.tap(find.text('Uzumzor'));
    expect(picked, 2);
    handle.dispose();
  });
}
