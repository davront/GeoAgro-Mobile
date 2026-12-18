import "dart:async";
import "dart:convert";
import "dart:developer";

import "package:dio/dio.dart";
import "package:flutter/material.dart";

import "app_repository.dart";
import "../../core/server/api/api.dart";
import "../../core/utils/dio_error_utils.dart";
import "../model/response/api_response.dart";
import "../../core/server/api/api_constants.dart";
import "../model/farmer/create_fermer_model.dart";
import '../../core/storage/app_storage.dart';
import '../../core/setting/setup.dart' show accessToken;

class AppRepositoryImpl implements AppRepo {
  const AppRepositoryImpl._();

  static final _inner = AppRepositoryImpl._();

  factory AppRepositoryImpl() => _inner;

  /// Last error message produced by a backend call. VMs that get `null`
  /// from a method can read this to surface the real reason to the user.
  static String? lastErrorMessage;

  static void _recordError(Object e) {
    if (e is DioException) {
      lastErrorMessage = DioErrorUtils.message(e);
    } else {
      lastErrorMessage = DioErrorUtils.messageFromAny(e);
    }
  }

  static void _clearError() => lastErrorMessage = null;

  /// Login method
  @override
  Future<ApiResponse> login(
      {required String username, required String password}) async {
    try {
      final response = await ApiService.post(
          ApiConst.apiLogin, {"username": username, "password": password});

      // Имя сохраняем только после успешного входа.
      if (response.statusCode == 200 || response.statusCode == 201) {
        await AppStorage.$write(key: StorageKey.username, value: username);
      }
      return response;
    } catch (e) {
      _recordError(e);
      return ApiResponse(
          statusCode: 500, data: {"message": DioErrorUtils.messageFromAny(e)});
    }
  }

  @override
  Future<String?> getPlantationsList({int? page, String? search}) async {
    _clearError();
    try {
      return await ApiService.get(
        ApiConst.apiPlantations,
        ApiParams.plantationsListParams(page: page ?? 1, search: search),
      );
    } catch (e) {
      _recordError(e);
      debugPrint("getPlantationsList error: $e");
      return null;
    }
  }

  /// Delete Plantation permanently (send to moderation)
  @override
  Future<String?> deletePlantation({required int id, String? reason}) async {
    try {
      final body = {
        "moderation_comment": [
          {"text": reason ?? "O'chirish so'rovi", "image": null}
        ]
      };

      final response =
          await ApiService.patch("${ApiConst.apiPlantations}$id/delete/", body);
      if (response != null) {
        debugPrint("deletePlantation: Response status: ${response.statusCode}");
        debugPrint("deletePlantation: Response data: ${response.data}");

        // Проверяем статус код
        if (response.statusCode == 200 || response.statusCode == 201) {
          return jsonEncode(response.data);
        } else {
          // Проверяем статус код 403
          if (response.statusCode == 403) {
            debugPrint(
                "deletePlantation: 403 Forbidden detected in response status");
            return "FORBIDDEN_403";
          }

          // Проверяем данные ответа на наличие информации об ошибке 403
          if (response.data != null) {
            try {
              final responseData = response.data;
              if (responseData is Map) {
                final detail =
                    responseData["detail"]?.toString().toLowerCase() ?? "";
                if (detail.contains("forbidden") ||
                    detail.contains("ruxsat") ||
                    detail.contains("доступ")) {
                  debugPrint("deletePlantation: 403 detected in response data");
                  return "FORBIDDEN_403";
                }
              } else if (responseData is String) {
                final responseStr = responseData.toLowerCase();
                if (responseStr.contains("forbidden") ||
                    responseStr.contains("ruxsat") ||
                    responseStr.contains("доступ") ||
                    responseStr.contains("403")) {
                  debugPrint(
                      "deletePlantation: 403 detected in response string");
                  return "FORBIDDEN_403";
                }
              }
            } catch (_) {
              // Игнорируем ошибки парсинга
            }
          }

          // Возвращаем данные об ошибке
          return jsonEncode(response.data);
        }
      }
      debugPrint("deletePlantation: Response is null");
      return null;
    } on DioException catch (e) {
      debugPrint(
          "deletePlantation: DioException - Status: ${e.response?.statusCode}");
      _recordError(e);
      debugPrint(
          "deletePlantation: DioException - Data: ${e.response?.data ?? e.message}");

      // Обработка ошибки 403 (Forbidden)
      if (e.response?.statusCode == 403) {
        debugPrint("deletePlantation: 403 Forbidden detected in DioException");
        return "FORBIDDEN_403";
      }

      // Если ответ содержит данные, проверяем их на наличие информации об ошибке 403
      if (e.response?.data != null) {
        try {
          final errorData = e.response!.data;
          if (errorData is Map) {
            final detail = errorData["detail"]?.toString().toLowerCase() ?? "";
            if (detail.contains("forbidden") ||
                detail.contains("ruxsat") ||
                detail.contains("доступ")) {
              debugPrint(
                  "deletePlantation: 403 detected in DioException error data");
              return "FORBIDDEN_403";
            }
          } else if (errorData is String) {
            final errorStr = errorData.toLowerCase();
            if (errorStr.contains("forbidden") ||
                errorStr.contains("ruxsat") ||
                errorStr.contains("доступ") ||
                errorStr.contains("403")) {
              debugPrint(
                  "deletePlantation: 403 detected in DioException error string");
              return "FORBIDDEN_403";
            }
          }
        } catch (_) {
          // Игнорируем ошибки парсинга
        }
      }

      // Возвращаем данные об ошибке для обработки в ViewModel
      if (e.response?.data != null) {
        return jsonEncode(e.response!.data);
      }
    } catch (e) {
      debugPrint("deletePlantation: Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  /// Get Plantation detail method
  @override
  Future<String?> getPlantationDetail({required int id}) async {
    try {
      final data = await ApiService.get(
          "${ApiConst.apiPlantations}$id/", ApiParams.emptyParams());
      return data;
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  /// Get related plantations for map view
  @override
  Future<String?> getRelatedPlantationsMap(int plantationId) async {
    try {
      final data = await ApiService.get(
          "${ApiConst.apiPlantations}$plantationId/related-map/",
          ApiParams.emptyParams());
      if (data == null) {
        debugPrint(
            "Related plantations map response is null for id=$plantationId");
      } else {
        debugPrint(
            "Related plantations map fetched for id=$plantationId (length=${data.length})");
      }
      return data;
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  /// Get user plantations for map display
  // ===== Nearby (GA-33) =====
  // ApiService.get отдаёт null на любой не-200 (400 за параметры, 429 за
  // лимит) — экран показывает общую ошибку и повторяет на следующем действии.
  @override
  Future<String?> getNearbyPlantations(Map<String, dynamic> params) =>
      _getNearby(ApiConst.apiPlantationsNearby, params);

  @override
  Future<String?> getNearbyPlantationsMap(Map<String, dynamic> params) =>
      _getNearby(ApiConst.apiPlantationsNearbyMap, params);

  Future<String?> _getNearby(String api, Map<String, dynamic> params) async {
    _clearError();
    try {
      return await ApiService.get(api, params);
    } on DioException catch (e) {
      debugPrint("$api error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("$api unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> getDistricts() =>
      _getNearby(ApiConst.apiGetDistrcts, ApiParams.emptyParams());

  // ===== Farmers API =====
  @override
  Future<String?> getFermersList({int? page}) async {
    try {
      debugPrint("🌾 Fetching farmers list, page: ${page ?? 1}");
      final data = await ApiService.get(
        ApiConst.apiFermers,
        ApiParams.pageParams(page: page ?? 1),
      );
      if (data != null) {
        debugPrint("✅ Farmers data received: ${data.length} characters");
      } else {
        debugPrint("❌ Farmers data is null");
      }
      return data;
    } on DioException catch (e) {
      debugPrint(
          "❌ Server error in getFermersList: ${e.response?.statusCode} - ${e.response?.data ?? e.message}");
      _recordError(e);
      debugPrint("❌ Request URL: ${ApiConst.baseUrl}${ApiConst.apiFermers}");
      debugPrint("❌ Request params: ${ApiParams.pageParams(page: page ?? 1)}");
    } catch (e) {
      debugPrint("❌ Unexpected error in getFermersList: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> searchFarmers({required int inn}) async {
    try {
      final data = await ApiService.get(
        ApiConst.apiFermers,
        ApiParams.searchFarmersParam(inn: inn),
      );
      return data;
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> getFarmerPlantations({required int farmerId}) async {
    try {
      final url = ApiConst.apiFarmerPlantations(farmerId: farmerId);

      final data = await ApiService.get(
        url,
        ApiParams.emptyParams(),
      );

      return data;
    } on DioException catch (e) {
      _recordError(e);

      // Обработка ошибки 403 (Forbidden)
      if (e.response?.statusCode == 403) {
        return "FORBIDDEN_403";
      }
    } catch (e) {
      _recordError(e);
    }
    return null;
  }

  @override
  Future<ApiResponse> updateFarmer(
      {required int id, required Map<String, dynamic> data}) async {
    try {
      // PATCH: [data] — только изменённые поля (бэк принимает частичную правку).
      final response =
          await ApiService.patch(ApiConst.apiUpdateFarmer(id), data);
      debugPrint("UpdateFarmer: Response status: ${response?.statusCode}");
      return ApiResponse(
        statusCode: response?.statusCode ?? 500,
        data: response?.data,
      );
    } catch (e) {
      debugPrint("UpdateFarmer: Error: $e");
      if (e is DioException && e.response != null) {
        return ApiResponse(
          statusCode: e.response!.statusCode ?? 500,
          data: e.response!.data,
        );
      }
      return ApiResponse(
        statusCode: 500,
        data: {"message": DioErrorUtils.messageFromAny(e)},
      );
    }
  }

  @override
  Future<ApiResponse> postNewFermer({required CreateFermerModel fermer}) async {
    try {
      final response =
          await ApiService.post(ApiConst.apiFermers, fermer.toJson());
      return response;
    } catch (e) {
      return ApiResponse(
        statusCode: 500,
        data: {"message": DioErrorUtils.messageFromAny(e)},
      );
    }
  }

  // ===== Fruits API =====
  // Справочники кешируются: без сети шторка мевы берёт последний ответ,
  // иначе плантацию офлайн не создать (мевали майдон обязателен).
  // Ошибка без кеша — null (раньше уходил текст ошибки вместо JSON).
  Future<String?> _cachedGet(
      String cacheKey, String api, Map<String, dynamic> params) async {
    try {
      final data = await ApiService.get(api, params);
      if (data != null) {
        await AppStorage.$writeCache(cacheKey, data);
        return data;
      }
    } catch (e) {
      debugPrint("Fruits API error ($cacheKey): $e");
      _recordError(e);
    }
    return AppStorage.$readCache(cacheKey);
  }

  @override
  Future<String?> getFruits() =>
      _cachedGet('fruits', ApiConst.apiFruits, ApiParams.emptyParams());

  @override
  Future<String?> getFruitsVerity({required String verity}) {
    final fruitId = int.tryParse(verity) ?? 0;
    return _cachedGet('fruit_varieties_$fruitId',
        ApiConst.apiFruitsVariety(fruitId), ApiParams.emptyParams());
  }

  // fruit передаётся query-параметром: раньше URL склеивался как
  // "rootstocks/" + "/?fruit=" → "//" → 404, подвои не грузились.
  // Бэкенд фильтрует по названию фрукта, не по id.
  @override
  Future<String?> getFruitsRootstocks({required String rootstocks}) =>
      _cachedGet('fruit_rootstocks_$rootstocks', ApiConst.apiFruitsRootstocks,
          {"fruit": rootstocks});

  // ===== Plantations create/update =====
  @override
  Future<ApiResponse> postCreatePlantationWithImages(
      {required Map<String, dynamic> body,
      required List<String> image,
      Map<String, String>? namedFiles,
      String? idempotencyKey}) async {
    try {
      final response = await ApiService.multipart(
          ApiConst.apiCreatePlantation, body, image,
          namedFiles: namedFiles, idempotencyKey: idempotencyKey);
      return response;
    } on DioException catch (e) {
      // Ответ сервера отдаём как ApiResponse; обрыв сети и таймаут —
      // исключением: DetailVM и очередь по нему уводят запрос в офлайн-ретрай.
      final res = e.response;
      if (res == null) rethrow;
      final code = res.statusCode ?? 500;
      return ApiResponse(
        statusCode: code,
        data: code >= 500
            ? {"message": "Serverda xatolik yuz berdi."}
            : res.data ?? {"message": DioErrorUtils.message(e)},
      );
    } on TimeoutException {
      rethrow;
    } catch (e) {
      log("postCreatePlantationWithImages: ${e.runtimeType}");
      return ApiResponse(
          statusCode: 500, data: {"message": DioErrorUtils.messageFromAny(e)});
    }
  }

  /// Records the user's GPS point into the plantation's location history.
  ///
  /// The create endpoint is multipart and silently drops `user_location`,
  /// and `mobile-update` accepts only JSON — so the point is delivered as
  /// a separate JSON PATCH after create. Возвращает HTTP-код; null — ответа
  /// сервера не было (сеть), решение о повторе — за очередью.
  Future<int?> sendUserLocation({
    required int plantationId,
    required double latitude,
    required double longitude,
    String? idempotencyKey,
  }) async {
    try {
      final response = await ApiService.patch(
        ApiConst.apiUpdatePlantation(plantationId),
        {
          "user_location": {"latitude": latitude, "longitude": longitude},
        },
        options: idempotencyKey == null
            ? null
            : Options(headers: {"Idempotency-Key": idempotencyKey}),
      );
      debugPrint(
          "sendUserLocation($plantationId): status=${response?.statusCode}");
      return response?.statusCode;
    } on DioException catch (e) {
      debugPrint("sendUserLocation($plantationId) error: ${e.type}");
      return e.response?.statusCode;
    } catch (e) {
      debugPrint("sendUserLocation($plantationId) error: $e");
      return null;
    }
  }

  @override
  Future<ApiResponse> editPlantation(
      {required int id, required Map<String, dynamic> body}) async {
    try {
      // 30 с, как было в ApiServiceV2: общие 2 мин слишком долго держат
      // экран сохранения.
      final response = await ApiService.patch(
        ApiConst.apiUpdatePlantation(id),
        body,
        options: Options(
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );
      return ApiResponse(
          statusCode: response?.statusCode ?? 500, data: response?.data);
    } on DioException catch (e) {
      // Как в create: ответ сервера (с телом ошибки валидации) отдаём как
      // ApiResponse, обрыв сети и таймаут — исключением, чтобы реальный
      // 5xx не путался с офлайном.
      final res = e.response;
      if (res == null) rethrow;
      final code = res.statusCode ?? 500;
      return ApiResponse(
        statusCode: code,
        // Сырое 5xx-тело (HTML/трейс) не отдаём — оно доходит до QueueScreen.
        data: code >= 500
            ? {"message": "Serverda xatolik yuz berdi."}
            : res.data ?? {"message": DioErrorUtils.message(e)},
      );
    } on TimeoutException {
      rethrow;
    } catch (e) {
      log("Error: $e");
      return ApiResponse(
        statusCode: 500,
        data: {"message": DioErrorUtils.messageFromAny(e)},
      );
    }
  }

  // ===== Images per-endpoint operations =====
  @override
  Future<ApiResponse> postPlantationImage(
      {required int id, required String filePath, String? idempotencyKey}) async {
    try {
      final response = await ApiService.postFile(
          ApiConst.apiUpdateImage(id), filePath,
          idempotencyKey: idempotencyKey);
      return response;
    } catch (e) {
      return ApiResponse(statusCode: 500, data: {"message": DioErrorUtils.messageFromAny(e)});
    }
  }

  /// Загружает deal_file/resolution_file через единственный endpoint,
  /// принимающий multipart для этих полей (не mobile-update — тот JSON-only).
  Future<ApiResponse> uploadPlantationDocFile({
    required int id,
    required String fieldName,
    required String filePath,
  }) async {
    try {
      final response = await ApiService.patchFile(
        ApiConst.apiPlantationFiles(id),
        fieldName,
        filePath,
      );
      return response;
    } catch (e) {
      return ApiResponse(statusCode: 500, data: {"message": DioErrorUtils.messageFromAny(e)});
    }
  }

  @override
  Future<String?> deletePlantationImage(
      {required int plantationId, required int imageId}) async {
    try {
      final data = await ApiService.delete(
          ApiConst.apiDeleteImage(plantationId, imageId));
      return data;
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  // ===== Misc =====
  // Профиль кэшируется в памяти на сессию: раньше его заново грузили 7
  // экранов (drawer, обе карты, статистика, ...). Ключ — accessToken:
  // после logout/login (accessToken = null/новый) кэш не переиспользуется.
  static String? _userInfoCache;
  static String? _userInfoCacheToken;

  /// [forceRefresh] — для cold start/login/экрана профиля, где флаги
  /// (isSpecialUser, limit_km) должны быть свежими с сервера.
  @override
  Future<String?> getUserInfo({bool forceRefresh = false}) async {
    final token = accessToken;
    if (!forceRefresh &&
        token != null &&
        _userInfoCache != null &&
        _userInfoCacheToken == token) {
      return _userInfoCache;
    }
    try {
      final data = await ApiService.get(
          ApiConst.apiGetUserInfo, ApiParams.emptyParams());
      if (data != null) {
        _userInfoCache = data;
        _userInfoCacheToken = token;
      }
      return data;
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> getFarmerById(int farmerId) async {
    try {
      final data = await ApiService.get(
          "${ApiConst.apiFermers}$farmerId/", ApiParams.emptyParams());
      return data;
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> getStatistics({String? status}) async {
    try {
      return await ApiService.get(ApiConst.apiStatistics, <String, dynamic>{
        if (status != null && status != "all") "status": status,
      });
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> getFarmersStatistics({
    int? districtId,
    int? regionId,
    String? status,
    int? plantedMonth,
    int offset = 0,
  }) async {
    try {
      final params = ApiParams.farmersStatisticsParams(
        districtId: districtId,
        regionId: regionId,
        status: status,
        plantedMonth: plantedMonth,
        offset: offset,
      );
      final data = await ApiService.get(ApiConst.apiFarmersStatistics, params);
      return data;
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> getRegionDistrictsStatistics(int regionId) async {
    try {
      final data = await ApiService.get(
          ApiConst.apiRegionDistrictsStatistics(regionId),
          ApiParams.emptyParams());
      return data;
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  // ===== Device Tokens API =====
  // /api/device-tokens/ существует, но нестабилен на бэкенде — часть
  // запросов 500-ит (похоже на необработанный unique constraint при
  // повторной регистрации того же device_token, не подтверждено без
  // серверных логов). Раньше эти методы были ошибочно превращены в
  // no-op, посчитав эндпоинт полностью мёртвым по нескольким ручным
  // проверкам, которые попали именно на 500 — на деле он иногда
  // отрабатывает успешно. Восстановлены реальные вызовы: try/catch уже
  // делает их best-effort, 500 просто вернёт null, не сломает login/logout.
  @override
  Future<String?> registerDeviceToken({
    required String token,
    required String platform,
    String? appVersion,
    String? deviceModel,
    String? osVersion,
  }) async {
    try {
      final body = <String, dynamic>{
        "device_token": token,
        "platform": platform,
        if (appVersion != null && appVersion.isNotEmpty)
          "app_version": appVersion,
        // Пока бэк не знает этих полей, DRF их молча игнорирует.
        if (deviceModel != null && deviceModel.isNotEmpty)
          "device_model": deviceModel,
        if (osVersion != null && osVersion.isNotEmpty) "os_version": osVersion,
      };

      final response = await ApiService.post(ApiConst.apiDeviceTokens, body);
      return jsonEncode(response.data);
    } on DioException catch (e) {
      debugPrint("registerDeviceToken error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("registerDeviceToken unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> getDeviceTokens() async {
    try {
      final data = await ApiService.get(ApiConst.apiDeviceTokens, {});
      return data;
    } on DioException catch (e) {
      debugPrint("getDeviceTokens error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("getDeviceTokens unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> removeDeviceToken({required String token}) async {
    try {
      final data =
          await ApiService.delete(ApiConst.apiDeviceTokenByToken(token));
      return data;
    } on DioException catch (e) {
      debugPrint("removeDeviceToken error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("removeDeviceToken unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  // ===== Notifications API =====
  @override
  Future<String?> getNotifications(
      {int limit = 20, int offset = 0, bool? unreadOnly, String? type}) async {
    try {
      final params = ApiParams.notificationsListParams(
          limit: limit, offset: offset, unreadOnly: unreadOnly, type: type);
      final data = await ApiService.get(ApiConst.apiNotifications, params);
      return data;
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> getUnreadNotificationsCount() async {
    try {
      final data = await ApiService.get(
          ApiConst.apiNotificationsUnreadCount, ApiParams.emptyParams());
      return data;
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> markNotificationsAsRead(
      {bool markAll = false, List<int>? ids}) async {
    try {
      final body = <String, dynamic>{};
      if (markAll) body['mark_all_as_read'] = true;
      if (ids != null && ids.isNotEmpty) body['notification_ids'] = ids;
      final response = await ApiService.patch(ApiConst.apiNotifications, body);
      return response?.toString();
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> markNotificationAsRead({required int id}) async {
    try {
      final response =
          await ApiService.patch("${ApiConst.apiNotifications}$id/", {});
      return response?.toString();
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> deleteNotification({required int id}) async {
    try {
      final data = await ApiService.delete("${ApiConst.apiNotifications}$id/");
      return data;
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  // ==== Comments ====
  @override
  Future<String?> getPlantationComments({required int plantationId}) async {
    try {
      final data = await ApiService.get(
        ApiConst.apiPlantationComments(plantationId),
        ApiParams.emptyParams(),
      );
      return data;
    } on DioException catch (e) {
      debugPrint("Server error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("Unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<ApiResponse> addPlantationComment(
      {required int plantationId,
      required String body,
      bool isModeration = false}) async {
    try {
      final requestData = {"body": body, "is_moderation": isModeration};
      log("📤 Adding comment to plantation $plantationId:");
      log("📤 Request data: ${jsonEncode(requestData)}");
      log("📤 is_moderation value: $isModeration (type: ${isModeration.runtimeType})");

      final response = await ApiService.post(
        ApiConst.apiPlantationComments(plantationId),
        requestData,
      );

      log("📥 Comment response status: ${response.statusCode}");
      log("📥 Comment response data: ${response.data}");

      return response;
    } catch (e) {
      log("Error adding comment: $e");
      return ApiResponse(
        statusCode: 500,
        data: {"message": DioErrorUtils.messageFromAny(e)},
      );
    }
  }

  // ==== Tasks ====
  @override
  Future<String?> getTasks({
    int page = 1,
    List<String>? statuses,
    bool? overdue,
    String? search,
    int? executor,
  }) async {
    _clearError();
    try {
      final data = await ApiService.get(
        ApiConst.apiTasks,
        ApiParams.tasksListParams(
          page: page,
          statuses: statuses,
          overdue: overdue,
          search: search,
          executor: executor,
        ),
      );
      debugPrint(
          "getTasks response: ${data == null ? 'null (not 200)' : '${data.length} chars'}");
      return data;
    } on DioException catch (e) {
      debugPrint("getTasks error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("getTasks unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> getTaskDetail({required int id}) async {
    _clearError();
    try {
      return await ApiService.get(
          ApiConst.apiTaskById(id), ApiParams.emptyParams());
    } on DioException catch (e) {
      debugPrint("getTaskDetail error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("getTaskDetail unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  @override
  Future<String?> getTasksStats({
    List<String>? statuses,
    bool? overdue,
    String? search,
    int? executor,
  }) async {
    _clearError();
    try {
      return await ApiService.get(
        ApiConst.apiTasksStats,
        ApiParams.tasksListParams(
          statuses: statuses,
          overdue: overdue,
          search: search,
          executor: executor,
        ),
      );
    } on DioException catch (e) {
      debugPrint("getTasksStats error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("getTasksStats unexpected error: $e");
      _recordError(e);
    }
    return null;
  }

  /// Смена статуса возвращает [ApiResponse], а не JSON-строку: на 400/403
  /// бэкенд присылает тело с готовым текстом ошибки по полям
  /// (`status`/`comment`/`detail`), его показываем пользователю.
  @override
  Future<ApiResponse> changeTaskStatus({
    required int id,
    required String status,
    String? comment,
    Map<String, double>? userLocation,
  }) async {
    _clearError();
    final body = <String, dynamic>{"status": status};
    if (comment != null && comment.isNotEmpty) body["comment"] = comment;
    if (userLocation != null) {
      body["user_location"] = {
        "latitude": userLocation["latitude"],
        "longitude": userLocation["longitude"],
      };
    }
    return ApiService.post(ApiConst.apiTaskStatus(id), body);
  }

  // ==== Users ====
  @override
  Future<String?> getUserById({required int id}) async {
    try {
      final data = await ApiService.get(
          ApiConst.apiUserById(id), ApiParams.emptyParams());
      return data;
    } on DioException catch (e) {
      debugPrint("getUserById error: ${e.response?.data ?? e.message}");
      _recordError(e);
    } catch (e) {
      debugPrint("getUserById unexpected error: $e");
      _recordError(e);
    }
    return null;
  }
}
