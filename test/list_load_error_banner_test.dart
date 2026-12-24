import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agro_employee_public/design_system/theme/app_theme.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/core/server/api/api_failure.dart';
import 'package:agro_employee_public/src/core/utils/api_error_parser.dart';
import 'package:agro_employee_public/src/core/widgets/load_error_banner.dart';
import 'package:agro_employee_public/src/data/model/plantation/plantations_list_model.dart';
import 'package:agro_employee_public/src/feature/home/view/widgets/plantation_list_or_grid_widget.dart';

class _Vm with LoadErrorSeq {}

/// Ошибка загрузки списка — тост поверх пустого состояния, один раз на
/// неудачу; список на экране при ошибке остаётся.
void main() {
  const err = '403 ruxsat yöq';

  Widget app(
    _Vm vm, {
    required bool isLoading,
    String? error,
    List<Result> items = const [],
    bool mounted = true,
  }) =>
      ScreenUtilInit(
        builder: (_, __) => MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: !mounted
                ? const SizedBox()
                : PlantationListStates(
                    isLoading: isLoading,
                    errorMessage: error,
                    errors: vm,
                    onRefresh: () async {},
                    emptyMessage: 'Bo‘sh',
                    items: items,
                    canLoadNext: false,
                    isFetchingMore: false,
                    onLoadMore: () {},
                    itemBuilder: (p) => Text('row ${p.id}'),
                  ),
          ),
        ),
      );

  Future<void> dismiss(WidgetTester tester) async {
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold)))
        .removeCurrentSnackBar();
    await tester.pumpAndSettle();
  }

  testWidgets('toast once per failure, also before mount; data kept',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final vm = _Vm();

    // Неудача до показа экрана: тост при первом построении.
    vm.errorSeq++;
    await tester.pumpWidget(app(vm, isLoading: false, error: err));
    await tester.pumpAndSettle();
    // Не экран ошибки и не «пока нет»: только как повторить.
    expect(find.text('Bo‘sh'), findsNothing);
    expect(find.text(AppStrings.pullToRefresh), findsOneWidget);
    expect(find.text(err), findsOneWidget);
    await dismiss(tester);

    // Перерисовка с той же ошибкой и экран, открытый заново, — без тоста.
    await tester.pumpWidget(app(vm, isLoading: false, error: err));
    await tester.pumpWidget(app(vm, isLoading: false, mounted: false));
    await tester.pumpWidget(app(vm, isLoading: false, error: err));
    await tester.pumpAndSettle();
    expect(find.text(err), findsNothing);

    // Повтор упал с тем же текстом, без кадра с null, — снова тост.
    vm.errorSeq++;
    await tester.pumpWidget(app(vm, isLoading: false, error: err));
    await tester.pumpAndSettle();
    expect(find.text(err), findsOneWidget);
    await dismiss(tester);

    // Данные есть, догрузка упала: строки на месте, тоста нет (её
    // показывает строка под списком).
    final items = [Result(id: 1)];
    await tester.pumpWidget(app(vm, isLoading: false, items: items));
    vm.errorSeq++;
    await tester
        .pumpWidget(app(vm, isLoading: false, items: items, error: 'x'));
    await tester.pumpAndSettle();
    expect(find.text('row 1'), findsOneWidget);
    expect(find.text('x'), findsNothing);
  });

  test('403 со стандартным текстом DRF — свой текст', () {
    final body = {
      'detail': 'You do not have permission to perform this action.'
    };
    expect(ApiFailure(403, ApiErrorParser.forPeople(body)).text,
        'Sizga ruxsat berilmagan.');
    expect(const ApiFailure(404, null).text, 'Maʼlumot topilmadi.');
    expect(const ApiFailure(403, 'Bu fermer boşqa tumanda').text,
        'Bu fermer boşqa tumanda');
    expect(const ApiFailure(401, null).text, isNull);
    expect(const ApiFailure(500, null).text, isNull);
    expect(const ApiFailure(0, null).text, isNull);
  });
}
