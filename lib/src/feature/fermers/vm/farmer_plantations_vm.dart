import 'dart:convert';
import 'dart:developer';

import 'package:flutter/material.dart';
import '../../../core/server/api/api.dart';
import '../../../core/server/api/api_constants.dart';
import '../../../core/utils/dio_error_utils.dart';
import '../../../data/model/farmer/farmer_plantation_model.dart';
import '../../../data/repository/app_repository_impl.dart';

class FarmerPlantationsVm extends ChangeNotifier {
  final AppRepositoryImpl _appRepositoryImpl = AppRepositoryImpl();

  List<FarmerPlantation> _plantations = [];
  bool _isLoading = false;
  String? _errorMessage;
  bool _isDisposed = false;

  /// Всего плантаций у фермера (`count`): ответ постраничный.
  int? count;

  /// Ссылка на следующую страницу из ответа; null — всё загружено.
  String? _next;
  bool isLoadingMore = false;

  /// Ошибка догрузки: список остаётся, внизу — «Qayta urinish».
  String? loadMoreError;

  /// Растёт с каждой перезагрузкой: старая догрузка отбрасывается.
  int _generation = 0;

  List<FarmerPlantation> get plantations => _plantations;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get hasMore => _next != null;

  /// Загружено больше одной страницы: перезагрузка сжала бы список до
  /// первой и сбила прокрутку.
  bool get loadedMore => _pages > 1;
  int _pages = 0;

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  /// [silent] — обновление жестом или после возврата с карточки: список
  /// не прячется под скелетон, ошибка возвращается для тоста.
  Future<String?> getFarmerPlantations(
      {required int farmerId, bool silent = false}) async {
    if (_isDisposed) return null;
    silent = silent && !_isLoading && _errorMessage == null;
    final gen = ++_generation;
    String? error;

    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
    }
    loadMoreError = null;
    isLoadingMore = false; // идущая догрузка устарела (gen)
    _safeNotifyListeners();

    try {
      AppRepositoryImpl.lastErrorMessage = null;
      final response =
          await _appRepositoryImpl.getFarmerPlantations(farmerId: farmerId);
      if (_isDisposed || gen != _generation) return null;

      if (response == "FORBIDDEN_403") {
        error = "Sizga ruxsat berilmagan";
      } else if (response != null) {
        _applyPage(response, append: false);
      } else {
        error = AppRepositoryImpl.lastErrorMessage ?? "Maʼlumotlar yuklanmadi";
      }
    } catch (e) {
      if (_isDisposed || gen != _generation) return null;
      log('FarmerPlantationsVm: load failed: $e');
      error = DioErrorUtils.messageFromAny(e);
    }
    if (!silent) {
      _errorMessage = error;
      _isLoading = false;
    }
    _safeNotifyListeners();
    return silent ? error : null;
  }

  /// Следующая страница по ссылке `next` из ответа.
  Future<void> loadMore() async {
    final next = _next;
    if (_isDisposed || next == null || isLoadingMore || _isLoading) return;
    final uri = sameHostUri(next);
    if (uri == null) {
      _next = null;
      return;
    }
    final gen = _generation;
    isLoadingMore = true;
    loadMoreError = null;
    _safeNotifyListeners();
    try {
      final data = await ApiService.get(uri.path, uri.queryParameters);
      if (_isDisposed || gen != _generation) return;
      if (data == null) {
        loadMoreError = "Server bilan boğliq xatolik yuzaga keldi.";
      } else {
        _applyPage(data, append: true);
      }
    } catch (e) {
      if (_isDisposed || gen != _generation) return;
      loadMoreError = DioErrorUtils.messageFromAny(e);
    } finally {
      if (!_isDisposed && gen == _generation) {
        isLoadingMore = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Ссылка `next`, если она на наш сервер (или относительная), иначе null.
  /// Токен уходит только на свой сервер; схему (http за прокси) берём
  /// из baseUrl — запрашиваем путь, а не чужой адрес целиком.
  static Uri? sameHostUri(String next) {
    final uri = Uri.tryParse(next);
    if (uri == null ||
        (uri.hasAuthority && uri.host != Uri.parse(ApiConst.baseUrl).host)) {
      return null;
    }
    return uri;
  }

  void _applyPage(String data, {required bool append}) {
    final json = jsonDecode(data);
    final page = FarmerPlantationResponse.fromJson(json);
    _plantations = append ? [..._plantations, ...page.results] : page.results;
    _pages = append ? _pages + 1 : 1;
    count = page.count > 0 ? page.count : _plantations.length;
    final next = json is Map ? json['next'] : null;
    _next = next is String && next.isNotEmpty ? next : null;
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
