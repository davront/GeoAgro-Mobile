import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../../localization/app_strings.dart';
import '../../../core/setting/setup.dart';
import '../../../core/utils/dio_error_utils.dart';
import '../../../core/widgets/load_error_banner.dart';
import '../../../data/model/task/task_models.dart';
import '../../../data/model/task/task_status.dart';
import '../../../data/repository/app_repository_impl.dart';

/// Список «моих задач»: всегда с фильтром по исполнителю, поэтому экран
/// одинаково ведёт себя для любой роли и не тащит чужие задачи региона.
/// Создание и приёмка задач живут в веб-кабинете, здесь их нет.
class TasksVm extends ChangeNotifier with LoadErrorSeq {
  final AppRepositoryImpl _repo;

  TasksVm(this._repo);

  /// При разлогине провайдер invalidate'ят, пока запрос ещё в полёте —
  /// ответ не должен звать notifyListeners у уничтоженного объекта.
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  final List<TaskListItem> tasks = [];
  final Set<TaskStatus> statusFilter = {};

  /// Счётчики по всем моим задачам, без фильтров экрана: бейдж на вкладке и
  /// число просроченных не должны прыгать от того, что выбрано на экране.
  TaskStats? overallStats;

  /// Счётчики для чипов статусов: учитывают фильтр просрочки, но не сам
  /// фильтр статусов — иначе после выбора «Yangi» остальные чипы показали бы
  /// нули и фильтр стало бы нечем пользоваться.
  TaskStats? statusStats;

  bool isLoading = false;
  bool isFetchingMore = false;
  bool overdueOnly = false;
  String? errorMessage;
  bool canLoadNext = false;

  int _page = 1;

  /// Номер последнего запроса списка: ответ на устаревший фильтр отбрасываем.
  int _seq = 0;

  /// [_seq] загрузки, начатой сменой фильтра.
  int _filterSeq = -1;

  /// Грузится именно фильтр, не pull-to-refresh: у того свой спиннер.
  bool get isFiltering => isLoading && _filterSeq == _seq;

  /// Фильтр, с которым загружен список на экране, — к нему откатываемся.
  Set<TaskStatus> _loadedStatuses = {};
  bool _loadedOverdue = false;

  bool get hasFilters => statusFilter.isNotEmpty || overdueOnly;

  int get activeCount => overallStats?.activeCount ?? 0;

  int get overdueCount => overallStats?.overdue ?? 0;

  List<String>? get _statusParam => statusFilter.isEmpty
      ? null
      : statusFilter.map((s) => s.apiValue).toList();

  bool? get _overdueParam => overdueOnly ? true : null;

  /// [withStats] выключают там, где счётчики заведомо не изменились —
  /// фильтр по статусу на них не влияет. Возвращает текст ошибки: если
  /// список уже на экране, экран покажет его тостом.
  Future<String?> load({bool isLoadMore = false, bool withStats = true}) async {
    if (isLoadMore && (!canLoadNext || isFetchingMore || isLoading)) {
      return null;
    }

    final seq = isLoadMore ? _seq : ++_seq;
    // _page меняем только после успеха: при ошибке на экране старый список,
    // и «ещё» должно догрузить его следующую страницу, а не первую.
    final page = isLoadMore ? _page : 1;
    if (isLoadMore) {
      isFetchingMore = true;
    } else {
      isLoading = true;
      isFetchingMore = false;
      errorMessage = null;
    }
    notifyListeners();

    String? error;
    try {
      final data = await _repo.getTasks(
        page: page,
        statuses: _statusParam,
        overdue: _overdueParam,
        executor: userId,
      );
      if (seq != _seq) return null;
      if (data == null) {
        error = AppRepositoryImpl.lastErrorMessage ?? AppStrings.networkError;
      } else {
        final response = TasksListResponse.fromDecoded(jsonDecode(data));
        if (!isLoadMore) tasks.clear();
        tasks.addAll(response.results);
        canLoadNext = response.hasNext;
        _page = page + 1;
        _loadedStatuses = {...statusFilter};
        _loadedOverdue = overdueOnly;
      }
    } catch (e, stack) {
      if (seq != _seq) return null;
      // В тексте ошибки разбора — куски ответа API (имена, районы):
      // в logcat release-сборки не пишем.
      if (kDebugMode) debugPrint('getTasks parse/load error: $e\n$stack');
      error = DioErrorUtils.messageFromAny(e);
    } finally {
      // Устаревший запрос флаги не трогает: ими владеет новый.
      if (seq == _seq) {
        errorMessage = error;
        if (error != null) errorSeq++;
        isLoading = false;
        isFetchingMore = false;
        notifyListeners();
      }
    }

    if (!isLoadMore && withStats && error == null) await loadStats();
    return error;
  }

  Future<String?> refresh() => load();

  /// Ошибку счётчиков не показываем — список уже сообщит о проблеме со связью.
  /// Без сети оставляем прежние счётчики, а не обнуляем чипы.
  Future<void> loadStats() async {
    // Вызовы пересекаются (вкладка, load, applyUpdated): применяем только
    // последний, и только если фильтр просрочки не сменился по пути.
    final seq = ++_statsSeq;
    final overdue = overdueOnly;
    final overall = await _fetchStats();
    if (overall == null || seq != _statsSeq) return;

    // Без фильтра просрочки распределение по статусам совпадает с общим,
    // второй запрос не нужен.
    final byStatus =
        overdue ? (await _fetchStats(overdue: true) ?? overall) : overall;
    if (seq != _statsSeq || overdue != overdueOnly) return;

    overallStats = overall;
    statusStats = byStatus;
    notifyListeners();
  }

  int _statsSeq = 0;

  Future<TaskStats?> _fetchStats({bool? overdue}) async {
    try {
      final data =
          await _repo.getTasksStats(overdue: overdue, executor: userId);
      if (data == null) return null;
      return TaskStats.fromDecoded(jsonDecode(data));
    } catch (_) {
      return null;
    }
  }

  Future<String?> toggleStatus(TaskStatus status) => _applyFilter(
        () {
          if (!statusFilter.remove(status)) statusFilter.add(status);
        },
        withStats: false,
      );

  Future<String?> toggleOverdue() =>
      _applyFilter(() => overdueOnly = !overdueOnly);

  Future<String?> clearFilters() => _applyFilter(() {
        statusFilter.clear();
        overdueOnly = false;
      });

  /// Фильтр не загрузился (нет сети), а на экране старый список — откатываем
  /// фильтр к тому, с которым этот список загружен, чтобы чипы совпадали
  /// со списком (даже если до этого был ещё один, устаревший запрос).
  Future<String?> _applyFilter(
    VoidCallback change, {
    bool withStats = true,
  }) async {
    final hadList = tasks.isNotEmpty;
    final seq = _filterSeq = _seq + 1;
    change();
    final error = await load(withStats: withStats);
    if (error != null && hadList && seq == _seq) {
      statusFilter
        ..clear()
        ..addAll(_loadedStatuses);
      overdueOnly = _loadedOverdue;
      errorMessage = null;
      notifyListeners();
    }
    return error;
  }

  /// После смены статуса на карточке — обновить строку в списке, не
  /// перезапрашивая всю страницу; счётчики пересчитываем.
  void applyUpdated(TaskDetail task) {
    if (_disposed) return;
    final index = tasks.indexWhere((t) => t.id == task.id);
    if (index != -1) tasks[index] = task;
    notifyListeners();
    loadStats();
  }
}
