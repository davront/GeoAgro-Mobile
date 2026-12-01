import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/localization/uz_material_localizations.dart';
import 'package:agro_employee_public/src/data/model/response/api_response.dart';
import 'package:agro_employee_public/src/data/model/task/task_status.dart';
import 'package:agro_employee_public/src/data/repository/app_repository_impl.dart';
import 'package:agro_employee_public/src/feature/tasks/vm/task_detail_vm.dart';
import 'package:agro_employee_public/src/feature/tasks/vm/tasks_vm.dart';

String _task(String status) =>
    jsonEncode({'id': 1, 'title': 'T', 'status': status});

String _stats(int total) => jsonEncode({'total': total, 'overdue': 0});

/// Ответы задаёт тест: каждый вызов забирает следующий Completer.
class _FakeRepo implements AppRepositoryImpl {
  final details = <Completer<String?>>[];
  final stats = <Completer<String?>>[];
  ApiResponse status = ApiResponse(statusCode: 200, data: null);

  /// Задан — ответ PATCH ждёт, пока тест его не завершит.
  Completer<ApiResponse>? statusGate;

  @override
  Future<String?> getTaskDetail({required int id}) =>
      (details..add(Completer())).last.future;

  final lists = <Completer<String?>>[];

  @override
  Future<String?> getTasks(
          {int page = 1,
          List<String>? statuses,
          bool? overdue,
          String? search,
          int? executor}) =>
      (lists..add(Completer())).last.future;

  @override
  Future<String?> getTasksStats(
          {List<String>? statuses,
          bool? overdue,
          String? search,
          int? executor}) =>
      (stats..add(Completer())).last.future;

  @override
  Future<ApiResponse> changeTaskStatus({
    required int id,
    required String status,
    String? comment,
    Map<String, double>? userLocation,
  }) async =>
      statusGate?.future ?? this.status;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('TaskDetailVm', () {
    test('403 с DRF detail — свой узбекский текст, 400 — текст сервера',
        () async {
      final repo = _FakeRepo();
      final vm = TaskDetailVm(repo, 1);
      repo.status = ApiResponse(statusCode: 403, data: {
        'detail': 'You do not have permission to perform this action.'
      });
      expect((await vm.apply(TaskAction.start)).errorMessage,
          AppStrings.taskNoPermission);

      repo.status =
          ApiResponse(statusCode: 404, data: {'detail': 'Не найдено.'});
      expect((await vm.apply(TaskAction.start)).errorMessage,
          AppStrings.taskNotFound);

      repo.status = ApiResponse(statusCode: 400, data: {
        'status': ['Нельзя сменить статус'],
      });
      expect((await vm.apply(TaskAction.start)).errorMessage,
          'Нельзя сменить статус');
    });

    test('ответ load, начатого до смены статуса, не перетирает новый статус',
        () async {
      final repo = _FakeRepo();
      final vm = TaskDetailVm(repo, 1);
      final loading = vm.load();
      repo.status = ApiResponse(
          statusCode: 200, data: jsonDecode(_task('in_progress')) as Map);
      expect((await vm.apply(TaskAction.start)).isOk, isTrue);

      repo.details.single.complete(_task('new'));
      expect(await loading, isNull);
      expect(vm.task!.status, TaskStatus.inProgress);
      expect(vm.isLoading, isFalse);
    });

    test('load во время смены статуса не перетирает новый статус', () async {
      final repo = _FakeRepo()..statusGate = Completer();
      final vm = TaskDetailVm(repo, 1);
      final applying = vm.apply(TaskAction.start);
      expect(await vm.load(), isNull);
      repo.statusGate!.complete(ApiResponse(
          statusCode: 200, data: jsonDecode(_task('in_progress')) as Map));
      expect((await applying).isOk, isTrue);

      expect(repo.details, isEmpty); // GET со старым статусом не ушёл
      expect(vm.task!.status, TaskStatus.inProgress);
      expect(vm.isLoading, isFalse);
    });

    test('ушли с экрана во время запроса — без notify после dispose', () async {
      final repo = _FakeRepo();
      final vm = TaskDetailVm(repo, 1);
      final loading = vm.load();
      vm.dispose();
      repo.details.single.complete(_task('new'));
      await loading; // в debug бросило бы «used after being disposed»
    });
  });

  test('TasksVm: устаревший ответ счётчиков отбрасывается', () async {
    final repo = _FakeRepo();
    final vm = TasksVm(repo);
    final first = vm.loadStats();
    final second = vm.loadStats();
    repo.stats[1].complete(_stats(5));
    await second;
    repo.stats[0].complete(_stats(9));
    await first;
    expect(vm.overallStats!.total, 5);
  });

  test('TasksVm: полоска фильтра — только для фильтра, не для refresh', () {
    final vm = TasksVm(_FakeRepo());
    vm.toggleStatus(TaskStatus.values.first);
    expect(vm.isFiltering, isTrue);
    vm.refresh();
    expect(vm.isLoading, isTrue);
    expect(vm.isFiltering, isFalse);
  });

  test('Material uz — на новом алфавите', () async {
    final l = await UzMaterialLocalizations.delegate.load(const Locale('uz'));
    expect(l.cancelButtonLabel, AppStrings.buttonCancel);
    expect(l.deleteButtonTooltip, AppStrings.buttonDelete);
    expect(l.copyButtonLabel, 'Nusxa oliş');
    expect(l.openAppDrawerTooltip, 'Navigatsiya menyusini oçiş');
    // Даты — от базовой локали, не сломались.
    expect(l.formatYear(DateTime(2026)), '2026');
    // 2026-11-25 — среда: «chorshanba» → «çorşanba».
    expect(l.formatFullDate(DateTime(2026, 11, 25)), contains('çorşanba'));
    expect(l.formatMediumDate(DateTime(2026, 11, 25)), contains('Çor'));
    expect(l.narrowWeekdays, contains('Ç'));
  });

  test('TasksVm: разлогин во время запроса — без notify после dispose',
      () async {
    final repo = _FakeRepo();
    final vm = TasksVm(repo);
    final loading = vm.load();
    vm.dispose();
    repo.lists.single.complete(null);
    await loading;
  });
}
