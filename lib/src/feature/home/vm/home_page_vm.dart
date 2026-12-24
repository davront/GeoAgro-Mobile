import 'dart:convert';
import 'dart:developer';

import 'package:flutter/material.dart';

import '../../../core/utils/api_error_parser.dart';
import '../../../core/utils/dio_error_utils.dart';
import '../../../core/widgets/load_error_banner.dart';
import '../../../data/model/plantation/plantations_list_model.dart';
import '../../../data/repository/app_repository_impl.dart';

class HomePageVm extends ChangeNotifier with LoadErrorSeq {
  final AppRepositoryImpl _appRepositoryImpl;
  final List<Result> plantationsList = [];

  bool _isLoading = false;
  bool _isFetchingMore = false;
  bool _isDeleting = false;
  String? errorMessage;

  /// Обновление первой страницы не удалось, но старый список остался на
  /// экране — показывается снекбаром, а не экраном ошибки.
  String? refreshError;
  String? deletMessage;
  int currentPage = 1;
  bool canLoadNext = true;
  String? _searchQuery;
  int _seq = 0;

  HomePageVm(this._appRepositoryImpl);

  bool get isLoading => _isLoading;
  bool get isFetchingMore => _isFetchingMore;
  bool get isDeleting => _isDeleting;

  String? get searchQuery => _searchQuery;

  void _setLoading(bool value) {
    if (!_isLoading && value) {
      _isLoading = value;
      _safeNotifyListeners();
    } else if (_isLoading && !value) {
      _isLoading = value;
      _safeNotifyListeners();
    }
  }

  void _setFetchingMore(bool value) {
    if (!_isFetchingMore && value) {
      _isFetchingMore = value;
      _safeNotifyListeners();
    } else if (_isFetchingMore && !value) {
      _isFetchingMore = value;
      _safeNotifyListeners();
    }
  }

  void _setDeleting(bool value) {
    if (!_isDeleting && value) {
      _isDeleting = value;
      _safeNotifyListeners();
    } else if (_isDeleting && !value) {
      _isDeleting = value;
      _safeNotifyListeners();
    }
  }

  void _safeNotifyListeners() {
    try {
      if (!_disposed) {
        notifyListeners();
      }
    } catch (e) {
      // VM was disposed, ignore
    }
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Новый поисковый запрос: список очищается и грузится заново.
  void search(String query) {
    final q = query.trim().isEmpty ? null : query.trim();
    if (q == _searchQuery) return;
    _searchQuery = q;
    plantationsList.clear();
    getPlantationsModel();
  }

  /// Первая страница (с текущим поиском) или следующая при [isLoadMore].
  /// Старый список виден, пока не придёт новый — без мигания skeleton.
  Future<void> getPlantationsModel({bool isLoadMore = false}) async {
    if (isLoadMore && (!canLoadNext || isFetchingMore || isLoading)) return;
    // Ответ устаревшего запроса (поиск сменился) отбрасываем.
    final seq = ++_seq;
    final page = isLoadMore ? currentPage : 1;

    try {
      errorMessage = null;
      refreshError = null;
      if (isLoadMore) {
        _setFetchingMore(true);
      } else {
        // Уведомляем всегда: search() мог очистить список, пока загрузка
        // уже шла, а ListView со старым itemCount упадёт на пустом списке.
        _isFetchingMore = false;
        _isLoading = true;
        _safeNotifyListeners();
      }

      final data = await _appRepositoryImpl.getPlantationsList(
        page: page,
        search: _searchQuery,
      );
      if (seq != _seq) return;

      if (data == null) {
        _fail(
            AppRepositoryImpl.lastErrorMessage ??
                "Server bilan boğliq xatolik yuzaga keldi.",
            isLoadMore);
      } else {
        try {
          final model = plantationsListModelFromJson(data);
          if (!isLoadMore) plantationsList.clear();
          plantationsList.addAll(model.results ?? []);
          currentPage = page + 1;
          canLoadNext = model.next != null;
        } catch (jsonError, stackTrace) {
          log("Json Parsing Error: $jsonError");
          log("Stack trace: $stackTrace");
          _fail("Maʼlumotlarni qayta işlaşda xatolik yuz berdi.", isLoadMore);
        }
      }
    } catch (e, stackTrace) {
      if (seq != _seq) return;
      log("Error in getPlantationsModel: $e");
      log("Stack trace: $stackTrace");
      _fail(DioErrorUtils.messageFromAny(e), isLoadMore);
    } finally {
      if (seq == _seq) {
        _setFetchingMore(false);
        _setLoading(false);
      }
    }
  }

  /// Неудачное обновление при непустом списке не стирает его (офлайн в
  /// поле — обычный случай): ошибка уходит в [refreshError].
  void _fail(String message, bool isLoadMore) {
    errorSeq++;
    if (!isLoadMore && plantationsList.isNotEmpty) {
      refreshError = message;
    } else {
      errorMessage = message;
    }
  }

  Future<bool> deletePlantationPermanently(
      {required int id, String? reason}) async {
    deletMessage = null;
    debugPrint(
        "Delete: Starting permanent deletion request for plantation ID: $id");

    _setDeleting(true);
    _safeNotifyListeners();

    try {
      final response =
          await _appRepositoryImpl.deletePlantation(id: id, reason: reason);
      if (response == null) {
        debugPrint("Delete failed: no response");
        deletMessage = "Server bilan boğliq xatolik yuzaga keldi.";
        return false;
      }
      final (:ok, :message) = deleteOutcome(response.statusCode, response.data);
      deletMessage = message;
      if (ok) plantationsList.removeWhere((plantation) => plantation.id == id);
      return ok;
    } catch (e) {
      deletMessage = "Internet bilan boğliq muammo yuzaga keldi.";
      return false;
    } finally {
      _setDeleting(false);
      _safeNotifyListeners();
    }
  }

  static const _forbidden = "Sizga ruxsat berilmagan";
  static const _deleteFailed = "Öçirişda xatolik yuz berdi";

  /// Итог запроса на удаление по статусу и телу ответа. Сначала код/статус
  /// (docs/backend-requests/2026-12-18-error-codes.md), затем — пока бэк
  /// кодов не шлёт — прежний поиск слов в тексте.
  @visibleForTesting
  static ({bool ok, String message}) deleteOutcome(int status, dynamic data) {
    final code = ApiErrorParser.code(data);
    if (status == 403 || code == 'forbidden') {
      return (ok: false, message: _forbidden);
    }
    if (code == 'already_requested') {
      return (ok: false, message: _alreadyRequested);
    }
    if (status == 202) return (ok: true, message: _sentToModeration);

    bool isForbidden(String text) {
      final lower = text.toLowerCase();
      return lower.contains("forbidden") ||
          lower.contains("ruxsat") ||
          lower.contains("доступ") ||
          lower.contains("permission") ||
          lower.contains("403");
    }

    if (data is! Map) {
      // Не JSON-объект: строка/список/пусто ("permission" тут не искали).
      final raw = jsonEncode(data).toLowerCase();
      if (raw.contains("forbidden") ||
          raw.contains("ruxsat") ||
          raw.contains("доступ") ||
          raw.contains("403")) {
        return (ok: false, message: _forbidden);
      }
      if (raw.contains("success")) {
        return (ok: true, message: "Plantatsiya muvaffaqiyatli öçirildi");
      }
      return (ok: false, message: _deleteFailed);
    }

    // Не-строковый detail репозиторий тоже проверял (через toString).
    final detail = data["detail"]?.toString();
    if (detail != null && isForbidden(detail)) {
      return (ok: false, message: _forbidden);
    }
    if (data.containsKey("error")) {
      final error = data["error"];
      final text = error is String ? error : error.toString();
      if (isForbidden(text)) return (ok: false, message: _forbidden);
      if (text.contains("аллақачон юборилган") ||
          text.contains("аллақачон ўчирилган") ||
          text.contains("уже отправлена") ||
          text.contains("уже удалена")) {
        return (ok: false, message: _alreadyRequested);
      }
      // Сырой текст сервера — только в лог.
      return (ok: false, message: _deleteFailed);
    }
    if (data.containsKey("detail")) {
      final text = detail ?? "null";
      if (text.contains("ўчирилди") ||
          text.contains("ўчириш") ||
          text.contains("модерацияга") ||
          text.contains("юборилди") ||
          text.contains("удален") ||
          text.contains("удаление") ||
          text.contains("модерацию") ||
          text.contains("отправлен")) {
        return (ok: true, message: _sentToModeration);
      }
    }
    return (ok: false, message: _deleteFailed);
  }

  static const _alreadyRequested =
      "Bu plantatsiya allaqaçon öçirişga yuborilgan";
  static const _sentToModeration = "Öçiriş sörovi moderatsiyaga yuborildi";
}
