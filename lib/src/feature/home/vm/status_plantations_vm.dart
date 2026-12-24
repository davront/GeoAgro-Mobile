import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/server/api/api.dart';
import '../../../core/server/api/api_constants.dart';
import '../../../core/utils/dio_error_utils.dart';
import '../../../core/widgets/load_error_banner.dart';
import '../../../data/model/plantation/plantations_list_model.dart';

/// Список плантаций одного статуса (approved / pending / rejected) с
/// пагинацией и поиском. Общий для трёх страниц из бокового меню.
class StatusPlantationsVm extends ChangeNotifier with LoadErrorSeq {
  final String status;

  /// Сортировать по дате создания, новые сверху.
  final bool newestFirst;

  StatusPlantationsVm(this.status, {this.newestFirst = false}) {
    fetch();
  }

  bool isLoading = true;
  bool isFetchingMore = false;
  String? errorMessage;

  /// Обновление первой страницы не удалось, но старый список остался на
  /// экране — показывается снекбаром, а не экраном ошибки.
  String? refreshError;
  final List<Result> list = [];
  int _page = 1;
  bool canLoadNext = true;
  String? _searchQuery;
  // Номер последнего запроса: ответ устаревшего запроса отбрасываем.
  int _seq = 0;
  bool _disposed = false;

  String? get searchQuery => _searchQuery;

  /// Новый поисковый запрос: список очищается и грузится заново.
  void search(String query) {
    final q = query.trim().isEmpty ? null : query.trim();
    if (q == _searchQuery) return;
    _searchQuery = q;
    list.clear();
    fetch();
  }

  /// Первая страница (с текущим поиском) или следующая при [isLoadMore].
  /// Старый список виден, пока не придёт новый — без мигания skeleton.
  Future<void> fetch({bool isLoadMore = false}) async {
    if (isLoadMore && (!canLoadNext || isFetchingMore || isLoading)) return;
    final seq = ++_seq;
    final page = isLoadMore ? _page : 1;

    errorMessage = null;
    refreshError = null;
    if (isLoadMore) {
      isFetchingMore = true;
    } else {
      isLoading = true;
      isFetchingMore = false;
    }
    _notify();

    try {
      final query = {
        ...ApiParams.plantationsListParams(
            status: status, page: page, search: _searchQuery),
        // Порядок задаёт сервер: новые первыми (-created_at), и с поиском тоже
        // (проверено 18.12.2026). `ordering` сервер пока не читает — параметр
        // заработает, когда бэк включит OrderingFilter.
        if (newestFirst) "ordering": "-created_at",
      };
      final data = await ApiService.get(ApiConst.apiPlantations, query);
      if (seq != _seq) return;
      if (data == null) {
        // Запрос идёт мимо репозитория: его lastErrorMessage мог остаться
        // от другого вызова — берём текст именно этого ответа.
        _fail(
            ApiService.lastFailure?.text ??
                "Server bilan boğliq xatolik yuzaga keldi.",
            isLoadMore);
      } else {
        final model = PlantationsListModel.fromJson(jsonDecode(data));
        if (!isLoadMore) list.clear();
        list.addAll([...?model.results]);
        _page = page + 1;
        canLoadNext = model.next != null;
      }
    } catch (e) {
      if (seq != _seq) return;
      _fail(DioErrorUtils.messageFromAny(e), isLoadMore);
    } finally {
      if (seq == _seq) {
        isFetchingMore = false;
        isLoading = false;
        _notify();
      }
    }
  }

  /// Неудачное обновление при непустом списке не стирает его (офлайн в
  /// поле — обычный случай): ошибка уходит в [refreshError].
  void _fail(String message, bool isLoadMore) {
    errorSeq++;
    if (!isLoadMore && list.isNotEmpty) {
      refreshError = message;
    } else {
      errorMessage = message;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
