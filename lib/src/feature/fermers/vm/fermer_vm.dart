import 'dart:convert';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:agro_employee_public/src/data/model/farmer/farmer_list_model.dart';

import '../../../core/utils/dio_error_utils.dart';
import '../../../core/widgets/load_error_banner.dart';
import '../../../data/repository/app_repository_impl.dart';

class FermerVm extends ChangeNotifier with LoadErrorSeq {
  bool isLoading = false; // Umumiy yuklanish holati
  bool canLoad = true; // Qo'shimcha yuklashga ruxsat flagi
  bool isFetchingMore = false; // Cheksiz skroll uchun yuklanish flagi

  int currentPage = 1; // Joriy sahifa
  String? errorMessage; // Xatolik xabari
  List<FarmerModel> fermersList = []; // Fermerlar ro'yxati

  final AppRepositoryImpl _appRepositoryImpl = AppRepositoryImpl();

  bool _isInitialized = false;

  // Search functionality
  final TextEditingController searchInnController = TextEditingController();
  bool isSearching = false;
  List<FarmerModel>? searchResults;
  String? searchErrorMessage;

  /// Растёт при новом поиске, очистке и правке текста: ответ на старый
  /// запрос отбрасывается.
  int _searchGen = 0;

  FermerVm() {
    // Инициализация будет выполнена при первом обращении
  }

  void initialize() {
    if (!_isInitialized) {
      _isInitialized = true;
      getFermers();
    }
  }

  void _setLoading(bool value) {
    isLoading = value;
    notifyListeners();
  }

  void _setFetchingMore(bool value) {
    isFetchingMore = value;
    notifyListeners();
  }

  /// Ошибка догрузки следующей страницы: список остаётся, внизу —
  /// «Qayta urinish». Пока не null, автодогрузка при скролле не идёт.
  String? loadMoreError;

  /// Растёт при каждой перезагрузке: ответ догрузки или старой
  /// перезагрузки, пришедший после новой, отбрасывается.
  int _generation = 0;

  /// Первая загрузка (список пуст) — скелетон и экран ошибки. Обновление
  /// при непустом списке и догрузка список не трогают: при ошибке
  /// данные остаются, а текст ошибки возвращается вызывающему (тост).
  Future<String?> getFermers({bool isLoadMore = false}) async {
    if (isLoadMore && (!canLoad || isFetchingMore || isLoading)) return null;

    final silent = !isLoadMore && fermersList.isNotEmpty;
    errorMessage = null;
    loadMoreError = null;
    if (isLoadMore) {
      _setFetchingMore(true);
    } else if (!silent) {
      _setLoading(true);
    } else {
      notifyListeners();
    }
    final page = isLoadMore ? currentPage : 1;
    final gen = isLoadMore ? _generation : ++_generation;

    String? error;
    var stale = false;
    try {
      AppRepositoryImpl.lastErrorMessage = null;
      final data = await _appRepositoryImpl.getFermersList(page: page);
      stale = gen != _generation;

      if (stale) {
        // Пока шёл запрос, список перезагрузили — ответ устарел.
      } else if (data == null) {
        error = AppRepositoryImpl.lastErrorMessage ??
            "Server bilan boğliq xatolik yuzaga keldi.";
      } else {
        try {
          final model = farmerListModelFromJson(data);
          final results = model.results ?? const <FarmerModel>[];
          if (!isLoadMore) fermersList.clear();
          fermersList.addAll(results);
          currentPage = page + 1;
          canLoad = model.results != null && model.next != null;
        } catch (jsonError) {
          log("getFermers: JSON parsing error: $jsonError");
          error = "Maʼlumotlarni qayta işlaşda xatolik yuz berdi.";
        }
      }
    } catch (e) {
      log("getFermers: $e");
      stale = gen != _generation;
      error = DioErrorUtils.messageFromAny(e);
    } finally {
      if (isLoadMore) {
        if (!stale) loadMoreError = error;
        _setFetchingMore(false);
      } else if (!stale) {
        // Устаревшая перезагрузка флаги не трогает — их ведёт новая.
        if (!silent) {
          errorMessage = error;
          if (error != null) errorSeq++;
        }
        _setLoading(false);
      }
    }
    return silent && !stale ? error : null;
  }

  Future<void> searchByInn() async {
    if (isSearching) return;
    final gen = ++_searchGen;
    final innText = searchInnController.text.trim();
    if (innText.isEmpty) {
      searchErrorMessage = "INN yoki ID kiriting";
      searchResults = null;
      notifyListeners();
      return;
    }

    try {
      final number = int.tryParse(innText);
      if (number == null) {
        searchErrorMessage = "Notöğri format";
        searchResults = null;
        notifyListeners();
        return;
      }

      isSearching = true;
      searchErrorMessage = null;
      notifyListeners();

      AppRepositoryImpl.lastErrorMessage = null;
      final data = await _appRepositoryImpl.searchFarmers(inn: number);
      if (gen != _searchGen) return;

      // Запрос упал (нет сети, 5xx) — это не «не найден». Поиск по ID
      // не пробуем: его 404 как раз и значит «не найден».
      if (data == null && AppRepositoryImpl.lastErrorMessage != null) {
        searchErrorMessage = AppRepositoryImpl.lastErrorMessage;
        searchResults = null;
        return;
      }

      if (data != null) {
        try {
          final model = farmerListModelFromJson(data);
          if (model.results != null && model.results!.isNotEmpty) {
            searchResults = model.results;
            searchErrorMessage = null;
            return;
          }
        } catch (jsonError) {
          log("JSON Parsing Error (INN search): $jsonError");
        }
      }

      if (innText.length < 9) {
        final idData = await _appRepositoryImpl.getFarmerById(number);
        if (gen != _searchGen) return;
        if (idData != null) {
          try {
            final json = jsonDecode(idData);
            if (json is Map<String, dynamic> && json['id'] != null) {
              final farmer = FarmerModel.fromJson(json);
              searchResults = [farmer];
              searchErrorMessage = null;
              return;
            }
          } catch (e) {
            log("ID search parse error: $e");
          }
        }
      }

      searchErrorMessage = "Bunday INN yoki ID böyiça fermer topilmadi";
      searchResults = null;
    } catch (e) {
      log("Error searching: $e");
      if (gen != _searchGen) return;
      searchErrorMessage = "Internet bilan boğliq muammo yuzaga keldi.";
      searchResults = null;
    } finally {
      // Устаревший запрос флаги не трогает — их уже сбросили.
      if (gen == _searchGen) {
        isSearching = false;
        notifyListeners();
      }
    }
  }

  /// Текст поиска изменился: прошлый запрос больше не про него.
  void onSearchChanged(String value) {
    _searchGen++;
    // Уведомляем, только если на экране что-то меняется, — не на каждую цифру.
    if (searchErrorMessage == null && !isSearching) return;
    searchErrorMessage = null;
    isSearching = false;
    notifyListeners();
  }

  void clearSearch() {
    _searchGen++;
    isSearching = false;
    searchInnController.clear();
    searchResults = null;
    searchErrorMessage = null;
    notifyListeners();
  }

  /// Провайдер инвалидируют при выходе — запрос может вернуться позже.
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    searchInnController.dispose();
    super.dispose();
  }
}
