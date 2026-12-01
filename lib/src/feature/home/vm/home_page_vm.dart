import 'dart:convert';
import 'dart:developer';

import 'package:flutter/material.dart';

import '../../../core/utils/dio_error_utils.dart';
import '../../../data/model/plantation/plantations_list_model.dart';
import '../../../data/repository/app_repository_impl.dart';

class HomePageVm extends ChangeNotifier {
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
      final data =
          await _appRepositoryImpl.deletePlantation(id: id, reason: reason);

      debugPrint("Delete response: '$data' (type: ${data.runtimeType})");

      if (data == null) {
        debugPrint("Delete failed: data is null");
        deletMessage = "Server bilan boğliq xatolik yuzaga keldi.";
        return false;
      } else {
        // Проверяем на ошибку 403 (Forbidden)
        if (data == "FORBIDDEN_403") {
          deletMessage = "Sizga ruxsat berilmagan";
          return false;
        }

        if (data == "success") {
          deletMessage = "Öçiriş sörovi moderatsiyaga yuborildi";
          plantationsList.removeWhere((plantation) => plantation.id == id);
          return true;
        }

        try {
          final jsonData = jsonDecode(data) as Map<String, dynamic>;
          debugPrint("Delete JSON parsed: $jsonData");

          // Проверяем на ошибку 403 в JSON ответе
          if (jsonData.containsKey("detail") && jsonData["detail"] is String) {
            final detail = jsonData["detail"] as String;
            final detailLower = detail.toLowerCase();
            if (detailLower.contains("forbidden") ||
                detailLower.contains("ruxsat") ||
                detailLower.contains("доступ") ||
                detailLower.contains("permission") ||
                detailLower.contains("403")) {
              debugPrint("Delete 403 error detected in detail: $detail");
              deletMessage = "Sizga ruxsat berilmagan";
              return false;
            }
          }

          if (jsonData.containsKey("error")) {
            final errorMessage = jsonData["error"] is String
                ? jsonData["error"] as String
                : jsonData["error"].toString();
            debugPrint("Delete error: $errorMessage");

            final errorLower = errorMessage.toLowerCase();
            if (errorLower.contains("forbidden") ||
                errorLower.contains("ruxsat") ||
                errorLower.contains("доступ") ||
                errorLower.contains("permission") ||
                errorLower.contains("403")) {
              debugPrint("Delete 403 error detected in error field");
              deletMessage = "Sizga ruxsat berilmagan";
              return false;
            }

            if (errorMessage.contains("аллақачон юборилган") ||
                errorMessage.contains("аллақачон ўчирилган") ||
                errorMessage.contains("уже отправлена") ||
                errorMessage.contains("уже удалена")) {
              deletMessage = "Bu plantatsiya allaqaçon öçirişga yuborilgan";
            } else {
              // Сырой текст сервера — только в лог.
              deletMessage = "Öçirişda xatolik yuz berdi";
            }
            return false;
          }

          if (jsonData.containsKey("detail")) {
            final detailMessage = jsonData["detail"] is String
                ? jsonData["detail"] as String
                : jsonData["detail"].toString();
            debugPrint("Delete detail message: $detailMessage");

            if (detailMessage.contains("ўчирилди") ||
                detailMessage.contains("ўчириш") ||
                detailMessage.contains("модерацияга") ||
                detailMessage.contains("юборилди") ||
                detailMessage.contains("удален") ||
                detailMessage.contains("удаление") ||
                detailMessage.contains("модерацию") ||
                detailMessage.contains("отправлен")) {
              debugPrint("Delete successful: detail message indicates success");
              deletMessage = "Öçiriş sörovi moderatsiyaga yuborildi";
              plantationsList.removeWhere((plantation) => plantation.id == id);
              return true;
            } else {
              debugPrint("Delete failed: detail message indicates failure");
              deletMessage = "Öçirişda xatolik yuz berdi";
              return false;
            }
          } else {
            debugPrint("Delete failed: no detail field in response");
            deletMessage = "Öçirişda xatolik yuz berdi";
            return false;
          }
        } catch (jsonError) {
          // Если не удалось распарсить JSON, проверяем строку на наличие ключевых слов ошибки 403
          final dataStr = data.toString().toLowerCase();
          if (dataStr.contains("forbidden") ||
              dataStr.contains("ruxsat") ||
              dataStr.contains("доступ") ||
              dataStr.contains("403")) {
            debugPrint("Delete 403 error detected in raw data");
            deletMessage = "Sizga ruxsat berilmagan";
            return false;
          }
          if (data.toString().toLowerCase().contains("success")) {
            deletMessage = "Plantatsiya muvaffaqiyatli öçirildi";
            plantationsList.removeWhere((plantation) => plantation.id == id);
            return true;
          }
          deletMessage = "Öçirişda xatolik yuz berdi";
          return false;
        }
      }
    } catch (e) {
      deletMessage = "Internet bilan boğliq muammo yuzaga keldi.";
      return false;
    } finally {
      _setDeleting(false);
      _safeNotifyListeners();
    }
  }
}
