import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:flutter/material.dart';
import '../../../core/utils/dio_error_utils.dart';
import '../../../core/widgets/load_error_banner.dart';
import '../../../data/repository/app_repository_impl.dart';
import '../../../../localization/app_strings.dart';

import '../../../data/model/farmer/district_area_stat_model.dart';
import '../../../data/model/farmer/farmer_statistics_model.dart';
import '../../../data/model/farmer/farmer_list_model.dart';

enum PlantationStatus { all, approved, rejected, pending }

extension PlantationStatusX on PlantationStatus {
  String get param => name;

  String get labelUz {
    switch (this) {
      case PlantationStatus.all:
        return "Barçasi";
      case PlantationStatus.approved:
        return "Tasdiqlangan";
      case PlantationStatus.rejected:
        return "Rad etilgan";
      case PlantationStatus.pending:
        return "Körib çiqilmoqda";
    }
  }
}

class FarmersStatisticsVm extends ChangeNotifier with LoadErrorSeq {
  bool isLoading = false;
  String? errorMessage;
  List<FarmerData>? statistics;

  /// Сколько всего фермеров по фильтру (`count` с сервера). Список
  /// приходит страницами по 20, поэтому `statistics.length` — только
  /// загруженная часть.
  int? totalCount;

  /// Точные итоги для плиток. Есть только у своего района без месяца:
  /// `/api/statistics/` других фильтров не понимает. null — плитки
  /// суммируют загруженную часть списка («≥»).
  StatisticsTotals? totals;

  bool hasMore = false;
  bool isLoadingMore = false;

  /// Ошибка догрузки страницы: список остаётся, внизу — «Qayta urinish».
  /// Пока не null, догрузка при скролле не идёт.
  String? loadMoreError;

  /// Растёт с каждым запросом списка: ответ на старый фильтр отбрасывается.
  int _generation = 0;
  int? districtId;
  int? regionId;
  int? _defaultDistrictId;
  int? _defaultRegionId;
  PlantationStatus selectedStatus = PlantationStatus.all;

  /// planted_month 1–12; null — все месяцы.
  int? plantedMonth;

  final TextEditingController searchInnController = TextEditingController();
  bool isSearching = false;
  List<FarmerModel>? searchResults;
  String? searchErrorMessage;

  /// Растёт при новом поиске, очистке и правке текста: ответ на старый
  /// запрос отбрасывается.
  int _searchGen = 0;

  /// Статистика только по своему району (не по всему региону) — сервер
  /// отдаёт разбивку по всем районам региона, здесь оставляем только тот,
  /// что совпадает с districtId юзера.
  DistrictAreaStat? myDistrictStat;
  bool isLoadingDistrictStat = false;

  final AppRepositoryImpl _appRepositoryImpl = AppRepositoryImpl();
  bool _isDisposed = false;

  FarmersStatisticsVm();

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  Map<int, String> get regions => AppLocalizedMaps.regions;

  void setStatus(PlantationStatus status) {
    selectedStatus = status;
    fetchStatistics();
  }

  void setPlantedMonth(int? month) {
    plantedMonth = month;
    fetchStatistics();
  }

  /// Выбран регион, а не «свой район» по умолчанию.
  bool get isRegionFiltered =>
      regionId != _defaultRegionId || districtId != _defaultDistrictId;

  bool get hasActiveFilters =>
      selectedStatus != PlantationStatus.all ||
      plantedMonth != null ||
      isRegionFiltered;

  void resetFilters() {
    selectedStatus = PlantationStatus.all;
    plantedMonth = null;
    regionId = _defaultRegionId;
    districtId = _defaultDistrictId;
    fetchStatistics();
  }

  /// null — свой район (по умолчанию). Запроса «все регионы» у API нет:
  /// без region/district сервер не отдаёт статистику.
  void setRegion(int? id) {
    if (id == null) {
      regionId = _defaultRegionId;
      districtId = _defaultDistrictId;
    } else {
      regionId = id;
      districtId = null;
    }
    fetchStatistics();
  }

  /// Инициализация (вызывается вручную при открытии страницы)
  Future<void> initialize() async {
    if (_isDisposed || (districtId != null && statistics != null)) return;
    isLoading = true;
    _safeNotifyListeners();
    await _getDistrictAndRegionIds();
    if (_isDisposed) return;

    if (districtId != null || regionId != null) {
      await fetchStatistics();
      unawaited(fetchMyDistrictStat());
    } else {
      // Без сети это не «нет района» — показываем причину.
      errorMessage =
          AppRepositoryImpl.lastErrorMessage ?? "Hudud maʼlumoti topilmadi";
      errorSeq++;
      isLoading = false;
      _safeNotifyListeners();
    }
  }

  Future<void> _getDistrictAndRegionIds() async {
    try {
      AppRepositoryImpl.lastErrorMessage = null;
      final userInfoData = await _appRepositoryImpl.getUserInfo();
      if (userInfoData != null) {
        final userInfo = jsonDecode(userInfoData);
        districtId = userInfo['district_id'];
        regionId = userInfo['region_id'];
        _defaultDistrictId = districtId;
        _defaultRegionId = regionId;
      }
    } catch (e) {
      log("FarmersStatisticsVM: user info: $e");
    }
  }

  /// [silent] — обновление жестом: данные не прячутся под скелетон, а
  /// ошибка не заменяет их экраном ошибки, а возвращается (тост).
  Future<String?> fetchStatistics({bool silent = false}) async {
    if (_isDisposed) {
      return null;
    }

    if (districtId == null && regionId == null) {
      return null;
    }

    // Пока идёт полная загрузка, тихий запрос её перебьёт (gen) — значит
    // снимать скелетон должен он.
    silent = silent && !isLoading && statistics != null && errorMessage == null;
    final gen = ++_generation;
    String? error;
    loadMoreError = null;
    if (!silent) {
      errorMessage = null;
      isLoading = true;
    }
    _safeNotifyListeners();

    try {
      AppRepositoryImpl.lastErrorMessage = null;
      final totalsFuture = districtId != null &&
              !isRegionFiltered &&
              plantedMonth == null
          ? _fetchTotals()
          : Future<StatisticsTotals?>.value();
      final data = await _appRepositoryImpl.getFarmersStatistics(
        districtId: districtId,
        regionId: regionId,
        status: selectedStatus.param,
        plantedMonth: plantedMonth,
      );
      // Причину — до ожидания итогов: их запрос перезаписал бы её своей.
      final failure = data == null ? AppRepositoryImpl.lastErrorMessage : null;
      final newTotals = await totalsFuture;

      if (_isDisposed || gen != _generation) return null;

      if (data == null) {
        error = failure ?? "Server bilan boğliq xatolik yuzaga keldi.";
      } else {
        try {
          final page = _parsePage(data);
          statistics = page.items;
          totalCount = page.count;
          hasMore = page.hasMore;
          totals = newTotals;
        } catch (jsonError) {
          log("FarmersStatisticsVM: parse: $jsonError");
          error = "Maʼlumotlarni qayta işlaşda xatolik yuz berdi.";
        }
      }
    } catch (e) {
      if (_isDisposed || gen != _generation) return null;
      error = DioErrorUtils.messageFromAny(e);
    }
    if (!silent) {
      errorMessage = error;
      if (error != null) errorSeq++;
      isLoading = false;
    }
    _safeNotifyListeners();
    return silent ? error : null;
  }

  Future<StatisticsTotals?> _fetchTotals() async {
    try {
      final data =
          await _appRepositoryImpl.getStatistics(status: selectedStatus.param);
      if (data == null) return null;
      return StatisticsTotals.fromJson(jsonDecode(data));
    } catch (e) {
      log("FarmersStatisticsVM: totals: $e");
      return null;
    }
  }

  /// Подгружает следующую страницу списка (вызывается при прокрутке к
  /// концу). Ошибка не сбрасывает уже загруженное — её показывает строка
  /// с повтором под списком.
  Future<void> loadMore() async {
    final loaded = statistics;
    if (_isDisposed ||
        !hasMore ||
        isLoadingMore ||
        isLoading ||
        loaded == null) {
      return;
    }
    isLoadingMore = true;
    loadMoreError = null;
    _safeNotifyListeners();
    try {
      AppRepositoryImpl.lastErrorMessage = null;
      final data = await _appRepositoryImpl.getFarmersStatistics(
        districtId: districtId,
        regionId: regionId,
        status: selectedStatus.param,
        plantedMonth: plantedMonth,
        offset: loaded.length,
      );
      if (_isDisposed) return;
      // Фильтр сменился, пока шёл запрос, — страница от старой выборки.
      if (!identical(loaded, statistics)) return;
      if (data == null) {
        loadMoreError = AppRepositoryImpl.lastErrorMessage ??
            "Server bilan boğliq xatolik yuzaga keldi.";
        return;
      }
      final page = _parsePage(data);
      statistics = [...loaded, ...page.items];
      totalCount = page.count ?? totalCount;
      hasMore = page.hasMore;
    } catch (e) {
      if (identical(loaded, statistics)) {
        loadMoreError = DioErrorUtils.messageFromAny(e);
      }
    } finally {
      if (!_isDisposed) {
        isLoadingMore = false;
        _safeNotifyListeners();
      }
    }
  }

  /// `{count, next, results}` после GA-16; голый массив — старый бэк.
  static ({List<FarmerData> items, int? count, bool hasMore}) _parsePage(
      String data) {
    final json = jsonDecode(data);
    if (json is Map<String, dynamic> && json['results'] != null) {
      final items = farmerStatisticsModelFromJson(jsonEncode(json['results']));
      return (
        items: items,
        count: json['count'] as int?,
        hasMore: json['next'] != null,
      );
    }
    final items = farmerStatisticsModelFromJson(data);
    return (items: items, count: items.length, hasMore: false);
  }

  /// Загружает разбивку по районам региона и оставляет только строку
  /// district_id юзера — сервер не даёт эндпоинт "статистика одного
  /// района", только "весь регион", фильтруем на клиенте.
  Future<void> fetchMyDistrictStat() async {
    if (_isDisposed || regionId == null || districtId == null) return;

    isLoadingDistrictStat = true;
    _safeNotifyListeners();

    try {
      final data =
          await _appRepositoryImpl.getRegionDistrictsStatistics(regionId!);
      if (_isDisposed || data == null) return;

      final decoded = jsonDecode(data);
      if (decoded is! List) return;
      final all = districtAreaStatsFromJson(decoded);
      DistrictAreaStat? found;
      for (final d in all) {
        if (d.districtId == districtId) {
          found = d;
          break;
        }
      }
      myDistrictStat = found;
    } catch (e) {
      log("FarmersStatisticsVM: district stat: $e");
    } finally {
      if (!_isDisposed) {
        isLoadingDistrictStat = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Жест обновления: при ошибке данные остаются, текст ошибки — для тоста.
  Future<String?> refresh() async {
    // Район не узнали при открытии (например, не было сети) — заново.
    if (districtId == null && regionId == null) {
      await initialize();
      return null;
    }
    unawaited(fetchMyDistrictStat());
    return fetchStatistics(silent: true);
  }

  Future<void> searchByInn() async {
    if (_isDisposed || isSearching) return;
    final gen = ++_searchGen;

    final innText = searchInnController.text.trim();
    if (innText.isEmpty) {
      searchErrorMessage = "INN kiriting";
      searchResults = null;
      _safeNotifyListeners();
      return;
    }

    try {
      final inn = int.tryParse(innText);
      if (inn == null) {
        searchErrorMessage = "Notöğri INN formati";
        searchResults = null;
        _safeNotifyListeners();
        return;
      }

      isSearching = true;
      searchErrorMessage = null;
      _safeNotifyListeners();

      AppRepositoryImpl.lastErrorMessage = null;
      final data = await _appRepositoryImpl.searchFarmers(inn: inn);

      if (_isDisposed || gen != _searchGen) return;

      if (data == null) {
        searchErrorMessage = AppRepositoryImpl.lastErrorMessage ??
            "Server bilan boğliq xatolik yuzaga keldi.";
        searchResults = null;
      } else {
        try {
          final model = farmerListModelFromJson(data);
          if (model.results != null && model.results!.isNotEmpty) {
            searchResults = model.results;
            searchErrorMessage = null;
          } else {
            searchErrorMessage = "Bunday INN böyiça fermer topilmadi";
            searchResults = null;
          }
        } catch (jsonError) {
          log("JSON Parsing Error: $jsonError");
          searchErrorMessage = "Maʼlumotlarni qayta işlaşda xatolik yuz berdi.";
          searchResults = null;
        }
      }
    } catch (e) {
      log("Error searching by INN: $e");
      if (!_isDisposed && gen == _searchGen) {
        searchErrorMessage = "Internet bilan boğliq muammo yuzaga keldi.";
        searchResults = null;
      }
    } finally {
      // Устаревший запрос флаги не трогает — их уже сбросили.
      if (!_isDisposed && gen == _searchGen) {
        isSearching = false;
        _safeNotifyListeners();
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
    _safeNotifyListeners();
  }

  void clearSearch() {
    if (_isDisposed) return;
    _searchGen++;
    isSearching = false;
    searchInnController.clear();
    searchResults = null;
    searchErrorMessage = null;
    _safeNotifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    searchInnController.dispose();
    super.dispose();
  }
}
