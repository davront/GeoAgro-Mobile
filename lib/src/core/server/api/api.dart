import "dart:async";
import "dart:convert";
import "package:l/l.dart";
import 'package:http_parser/http_parser.dart';
import 'package:mime/mime.dart';
import "package:dio/dio.dart";
import "package:flutter/foundation.dart";
import "package:pretty_dio_logger/pretty_dio_logger.dart";
import "package:package_info_plus/package_info_plus.dart";

import "api_constants.dart";
import "api_failure.dart";
import "../../utils/api_error_parser.dart";
import "../../storage/app_storage.dart";
import "../../utils/dio_error_utils.dart";
import "../interceptors/client_info_interceptor.dart";
import "../interceptors/connectivity_interceptor.dart";
import "../interceptors/performance_interceptor.dart";
import "../interceptors/token_interceptor.dart";
import "../interceptors/secure_logger_interceptor.dart";
import "../../../data/model/response/api_response.dart";
import "../../setting/setup.dart";

@immutable
class ApiService {
  const ApiService._();

  static Dio? _dio;

  /// Один Dio на приложение: новый на каждый запрос — это новое
  /// TCP+TLS-соединение (0,5–1 с на мобильной сети). Заголовки — свежие
  /// на каждый вызов (токен меняется после refresh/логина).
  static Future<Dio> initDio() async {
    final headers = await ApiService.getHeaders();
    final cached = _dio;
    if (cached != null) return cached..options.headers = headers;
    final dio = _dio = Dio(
      BaseOptions(
        baseUrl: ApiConst.baseUrl,
        headers: headers,
        connectTimeout: ApiConst.connectionTimeout,
        receiveTimeout: ApiConst.sendTimeout,
        sendTimeout: ApiConst.sendTimeout,
        validateStatus: (status) =>
            status != null && status < 500 && status != 401,
      ),
    );

    // Общий пул соединений с refresh/повтором в TokenInterceptor.
    dio.httpClientAdapter =
        TokenInterceptor.instance.refreshDio.httpClientAdapter;
    dio.interceptors.addAll([
      ClientInfoInterceptor(),
      TokenInterceptor.instance,
      ConnectivityInterceptor(),
      PerformanceInterceptor(),
      // Secure logger (masks sensitive data) - always enabled in debug
      SecureLoggerInterceptor(),
      // PrettyDioLogger for detailed logs (only in debug mode, shows masked data)
      // Note: SecureLoggerInterceptor already logs, so PrettyDioLogger is optional
      if (kDebugMode)
        PrettyDioLogger(
          requestHeader: false, // Already logged by SecureLoggerInterceptor
          requestBody: false, // Already logged by SecureLoggerInterceptor
          responseHeader: false,
          responseBody: false,
          compact: true,
          enabled: false, // Disabled - using SecureLoggerInterceptor instead
        ),
    ]);

    return dio;
  }

  static String? _appVersion;

  static Future<Map<String, String>> getHeaders({bool isUpload = false}) async {
    final headers = <String, String>{
      "Content-type":
          isUpload ? "multipart/form-data" : "application/json; charset=UTF-8",
      // "Accept": isUpload ? "multipart/form-data" : "application/json; charset=UTF-8",
    };

    final token = accessToken ??
        await AppStorage.$read(key: StorageKey.accessToken) ??
        "";

    if (token.isNotEmpty) {
      // l.d("🔐 API: Using token (starts with): ${token.substring(0, token.length > 10 ? 10 : token.length)}...");
      headers.putIfAbsent("Authorization", () => "Bearer $token");
    } else {
      l.w("⚠️ API: No token found for headers!");
    }

    // Добавляем версию приложения в заголовки
    try {
      final version =
          _appVersion ??= (await PackageInfo.fromPlatform()).version;
      headers.putIfAbsent("flutter-version", () => version);
    } catch (e) {
      l.w("⚠️ API: Failed to get app version: $e");
      // Если не удалось получить версию, используем fallback
      headers.putIfAbsent("flutter-version", () => "4.0.0");
    }

    return headers;
  }

  /// Последний неуспешный [get] / [delete] (null после успеха).
  static ApiFailure? lastFailure;

  /// 5xx — текст не показываем: там бывают сырые исключения сервера;
  /// 401 — тоже: это тексты simplejwt про токен, сессией занимается
  /// TokenInterceptor.
  static ApiFailure _failure(int status, dynamic data) => ApiFailure(
      status,
      status >= 500 || status == 401 ? null : ApiErrorParser.forPeople(data));

  static Future<String?> get(String api, Map<String, dynamic> params) async {
    lastFailure = null;
    try {
      final response =
          await (await initDio()).get<dynamic>(api, queryParameters: params);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return jsonEncode(response.data);
      } else {
        lastFailure = _failure(response.statusCode ?? 0, response.data);
        return null;
      }
    } on TimeoutException catch (_) {
      lastFailure = const ApiFailure(0, null);
      l.e("The connection has timed out, Please try again!");
      rethrow;
    } on DioException catch (e) {
      lastFailure =
          _failure(e.response?.statusCode ?? 0, e.response?.data);
      // Let the interceptor handle 401 errors
      l.e(e.response.toString());
      rethrow;
    } on Object catch (e) {
      l.e(e.toString());
      rethrow;
    }
  }

  static Future<ApiResponse> post(String api, Map<String, dynamic> data,
      [Map<String, dynamic> params = const <String, dynamic>{}]) async {
    try {
      final dio = await initDio();
      final headers = await getHeaders(isUpload: false);

      final response = await dio.post<dynamic>(
        api,
        data: jsonEncode(data),
        queryParameters: params,
        options: Options(headers: headers),
      );

      return ApiResponse(
          statusCode: response.statusCode ?? 500, data: response.data);
    } on DioException catch (e) {
      // Let the interceptor handle 401 errors
      return ApiResponse(
          statusCode: e.response?.statusCode ?? 500,
          data: e.response?.data ?? {"message": DioErrorUtils.message(e)},
          error: e.response == null ? e : null);
    } catch (e) {
      return ApiResponse(statusCode: 500, data: {"message": "Kutilmagan xatolik yuz berdi."});
    }
  }

  static Future<ApiResponse> multipart(
      String api, Map<String, dynamic> body, List<String> filePaths,
      {Map<String, String>? namedFiles, String? idempotencyKey}) async {
    try {
      final formData = FormData();

      // Add files to form data
      if (filePaths.isNotEmpty) {
        for (var i = 0; i < filePaths.length; i++) {
          formData.files.add(MapEntry("images[$i][images]",
              await MultipartFile.fromFile(filePaths[i])));
        }
      }

      // deal_file/resolution_file — single named files, sent under their
      // own field name (not the images[i][images] array above).
      if (namedFiles != null) {
        for (final entry in namedFiles.entries) {
          formData.files.add(
              MapEntry(entry.key, await MultipartFile.fromFile(entry.value)));
        }
      }

      // Add all other fields from body to form data
      body.forEach((key, value) {
        if (value != null) {
          // Handle nested objects like coordinates and investments
          if (value is List &&
              (key == 'coordinates' ||
                  key == 'investments' ||
                  key == 'trellises' ||
                  key == "reservoirs" ||
                  key == "subsidies")) {
            l.d("📤 API: Processing $key as array with ${value.length} items");
            for (var i = 0; i < value.length; i++) {
              if (value[i] is Map) {
                value[i].forEach((nestedKey, nestedValue) {
                  if (nestedValue != null) {
                    final fieldKey = '$key[$i][$nestedKey]';
                    final fieldValue = nestedValue.toString();
                    formData.fields.add(
                      MapEntry(fieldKey, fieldValue),
                    );
                  }
                });
              }
            }
          } else if (value is List && key == 'kontur_number') {
            // Send as indexed list fields: kontur_number[0], kontur_number[1], ...
            for (var i = 0; i < value.length; i++) {
              final v = value[i];
              if (v == null) continue;
              formData.fields.add(MapEntry('$key[$i]', v.toString()));
            }
          } else {
            // Handle simple string fields (including comments)
            final fieldValue = value.toString();
            formData.fields.add(MapEntry(key, fieldValue));
            if (key == 'comments') {
              l.d("📝 API: Adding comments field: $key = $fieldValue");
            }
          }
        } else {
          l.d("⚠️ API: Field $key is null, skipping");
        }
      });

      // Log all form data fields for debugging
      l.d("📦 API: Total form data fields: ${formData.fields.length}");
      final userLocationFields = formData.fields
          .where((field) => field.key.contains('user_location'))
          .toList();
      l.d("📦 API: user_location/user_locations fields in form data: ${userLocationFields.length}");
      for (var field in userLocationFields) {
        l.d("📦 API: Form field: ${field.key} = ${field.value}");
      }

      // Log all field keys for debugging
      l.d("📦 API: All form data field keys:");
      for (var field in formData.fields) {
        if (field.key.contains('user_location') ||
            field.key.contains('coordinates') ||
            field.key.contains('district')) {
          l.d("📦 API: Key: ${field.key}, Value: ${field.value}");
        }
      }

      final response = await (await initDio()).post<dynamic>(
        api,
        data: formData,
        options: Options(
          // headers: {
          //   'Content-Type': 'multipart/form-data',
          // },

          headers: {
            ...await ApiService.getHeaders(isUpload: true),
            if (idempotencyKey != null) "Idempotency-Key": idempotencyKey,
          },
        ),
      );

      return ApiResponse(
          statusCode: response.statusCode ?? 500, data: response.data);

      // if (response.statusCode == 200 || response.statusCode == 201) {
      //   return jsonEncode(response.data);
      // } else {
      //   log("Respone statuscode : ${response.statusCode}");
      //   return null;
      // }
    } on TimeoutException catch (_) {
      l.e("The connection has timed out, Please try again!");
      rethrow;
    } on DioException catch (e) {
      // Let the interceptor handle 401 errors
      l.e(e.response.toString());
      rethrow;
    } on Object catch (e) {
      l.e(e.toString());
      rethrow;
    }
  }

  /// Загружает файл под произвольным именем поля через PATCH multipart.
  /// Используется для deal_file/resolution_file на
  /// `/api/plantations/{id}/` — тот endpoint (не mobile-update) единственный
  /// принимает multipart для этих полей; mobile-update — JSON-only.
  static Future<ApiResponse> patchFile(
      String api, String fieldName, String filePath,
      {Map<String, dynamic>? extraFields}) async {
    try {
      final mimeType = lookupMimeType(filePath) ?? 'application/octet-stream';
      final type = mimeType.split('/');
      final formData = FormData.fromMap({
        if (extraFields != null) ...extraFields,
        fieldName: await MultipartFile.fromFile(
          filePath,
          contentType:
              MediaType(type.first, type.length > 1 ? type[1] : 'octet-stream'),
        ),
      });

      final response = await (await initDio()).patch<dynamic>(
        api,
        data: formData,
        options: Options(
          headers: await ApiService.getHeaders(isUpload: true),
        ),
      );

      return ApiResponse(
          statusCode: response.statusCode ?? 500, data: response.data);
    } on TimeoutException catch (_) {
      l.e("The connection has timed out, Please try again!");
      rethrow;
    } on DioException catch (e) {
      l.e(e.response.toString());
      return ApiResponse(
          statusCode: e.response?.statusCode ?? 500,
          data: e.response?.data ?? {"message": DioErrorUtils.message(e)});
    } on Object catch (e) {
      l.e(e.toString());
      return ApiResponse(statusCode: 500, data: {"message": "Kutilmagan xatolik yuz berdi."});
    }
  }

  /// [idempotencyKey] — один и тот же на повторах одной загрузки, чтобы
  /// бэкенд мог отбросить дубль.
  static Future<ApiResponse> postFile(String api, String filePath,
      {String? idempotencyKey}) async {
    try {
      final mimeType = lookupMimeType(filePath) ?? 'image/jpeg';
      final type = mimeType.split('/');
      final formData = FormData.fromMap({
        'image': await MultipartFile.fromFile(
          filePath,
          contentType:
              MediaType(type.first, type.length > 1 ? type[1] : 'jpeg'),
        ),
      });

      final response = await (await initDio()).post<dynamic>(
        api,
        data: formData,
        options: Options(
          headers: {
            ...await ApiService.getHeaders(isUpload: true),
            if (idempotencyKey != null) "Idempotency-Key": idempotencyKey,
          },
        ),
      );

      return ApiResponse(
          statusCode: response.statusCode ?? 500, data: response.data);
    } on TimeoutException catch (_) {
      l.e("The connection has timed out, Please try again!");
      rethrow;
    } on DioException catch (e) {
      return ApiResponse(
          statusCode: e.response?.statusCode ?? 500,
          data: e.response?.data ?? {"message": DioErrorUtils.message(e)});
    } catch (e) {
      return ApiResponse(statusCode: 500, data: {"message": "Kutilmagan xatolik yuz berdi."});
    }
  }

  /// PUT method that returns ApiResponse
  static Future<Response?> patch(String api, Map<String, dynamic> data,
      {Options? options}) async {
    try {
      final response = await (await initDio())
          .patch<dynamic>(api, data: data, options: options);
      // Возвращаем ответ независимо от статус кода для обработки ошибок
      return response;
    } on TimeoutException catch (_) {
      l.e("The connection has timed out, Please try again!");
      rethrow;
    } on DioException catch (e) {
      // Let the interceptor handle 401 errors. Тело ответа не логируем —
      // в нём могут быть данные плантации.
      l.e("PATCH failed: ${e.type} ${e.response?.statusCode}");
      rethrow;
    } on Object catch (_) {
      rethrow;
    }
  }

  /// [Delete Method]
  /// Итог DELETE: "success", "not_found" (404 — для фото «уже нет» = цель)
  /// или текст ошибки от сервера. JSON-тело Dio отдаёт уже разобранным
  /// (Map): раньше его `toString()` разбирали как JSON, разбор падал, и
  /// удачное удаление с ответом 200 считалось ошибкой.
  @visibleForTesting
  static String deleteResult(int? status, dynamic data) {
    if (status == 404) return "not_found";
    final text = data == null
        ? null
        : data is String
            ? data
            : jsonEncode(data);
    if (status == null || status < 200 || status >= 300) {
      return text ?? "error";
    }
    if (data is Map && data.containsKey("error")) return text!;
    if (data is String) {
      final lower = data.toLowerCase();
      if (lower.contains("error") ||
          lower.contains("no plantation") ||
          lower.contains("matches") ||
          lower.contains("query")) {
        return data;
      }
    }
    return "success";
  }

  static Future<String?> delete(String api,
      [Map<String, dynamic>? params]) async {
    lastFailure = null;
    try {
      final response =
          await (await initDio()).delete<dynamic>(api, queryParameters: params);
      final code = response.statusCode ?? 0;
      if (code >= 400) lastFailure = _failure(code, response.data);
      return deleteResult(response.statusCode, response.data);
    } on TimeoutException catch (_) {
      l.e("The connection has timed out, Please try again!");
      rethrow;
    } on DioException catch (e) {
      l.e(e.response.toString());
      // Если статус 204, считаем успехом
      if (e.response?.statusCode == 204) {
        return "success";
      }

      // Если статус 200, но есть данные об ошибке, возвращаем их
      if (e.response?.statusCode == 200 && e.response?.data != null) {
        return e.response!.data.toString();
      }

      rethrow;
    } on Object catch (_) {
      rethrow;
    }
  }
}

// extension ListFileToFormData on List<File> {
//   Future<FormData> mappedFormData({required bool isPickedFile}) async => FormData.fromMap(
//         <String, MultipartFile>{
//           for (var v in this) ...{
//             DateTime.now().toString(): MultipartFile.fromBytes(
//               isPickedFile ? v.readAsBytesSync() : (await rootBundle.load(v.path)).buffer.asUint8List(),
//               filename: v.path.substring(v.path.lastIndexOf("/")),
//             ),
//           },
//         },
//       );
// }
