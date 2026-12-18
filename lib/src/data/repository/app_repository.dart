import '../model/response/api_response.dart';
import '../model/farmer/create_fermer_model.dart';

abstract class AppRepo {
  // AppRepo._();

  Future<ApiResponse> login(
      {required String username, required String password});

  Future<String?> getPlantationsList({int? page, String? search});

  Future<ApiResponse?> deletePlantation({required int id, String? reason});

  Future<String?> getPlantationDetail({required int id});

  Future<String?> getRelatedPlantationsMap(int plantationId);

  Future<String?> getNearbyPlantations(Map<String, dynamic> params);

  Future<String?> getNearbyPlantationsMap(Map<String, dynamic> params);

  Future<String?> getDistricts();

  Future<String?> getFermersList({int? page});

  Future<String?> searchFarmers({required int inn});

  Future<String?> getFarmerPlantations({required int farmerId});

  Future<ApiResponse> postNewFermer({required CreateFermerModel fermer});

  Future<ApiResponse> updateFarmer(
      {required int id, required Map<String, dynamic> data});

  Future<String?> getFruits();

  Future<String?> getFruitsVerity({required String verity});

  Future<String?> getFruitsRootstocks({required String rootstocks});

  Future<ApiResponse> postCreatePlantationWithImages(
      {required Map<String, dynamic> body,
      required List<String> image,
      Map<String, String>? namedFiles,
      String? idempotencyKey});

  Future<ApiResponse> editPlantation(
      {required int id, required Map<String, dynamic> body});

  // Images per-endpoint operations
  Future<ApiResponse> postPlantationImage(
      {required int id, required String filePath, String? idempotencyKey});
  Future<String?> deletePlantationImage(
      {required int plantationId, required int imageId});

  Future<String?> getUserInfo({bool forceRefresh = false});

  Future<String?> getFarmerById(int farmerId);

  Future<String?> getFarmersStatistics({
    int? districtId,
    int? regionId,
    String? status,
    int? plantedMonth,
    int offset = 0,
  });

  Future<String?> getRegionDistrictsStatistics(int regionId);

  Future<String?> getStatistics({String? status});

  // ==== Device tokens (FCM) ====
  Future<String?> registerDeviceToken({
    required String token,
    required String platform,
    String? appVersion,
    String? deviceModel,
    String? osVersion,
  });
  Future<String?> removeDeviceToken({required String token});
  Future<String?> getDeviceTokens();

  // ==== Notifications ====
  Future<String?> getNotifications(
      {int limit = 20, int offset = 0, bool? unreadOnly, String? type});
  Future<String?> getUnreadNotificationsCount();
  Future<String?> markNotificationsAsRead(
      {bool markAll = false, List<int>? ids});
  Future<String?> markNotificationAsRead({required int id});
  Future<String?> deleteNotification({required int id});

  // ==== Comments ====
  Future<String?> getPlantationComments({required int plantationId});
  Future<ApiResponse> addPlantationComment(
      {required int plantationId,
      required String body,
      bool isModeration = false});

  // ==== Users ====
  Future<String?> getUserById({required int id});

  // ==== Tasks ====
  Future<String?> getTasks({
    int page = 1,
    List<String>? statuses,
    bool? overdue,
    String? search,
    int? executor,
  });
  Future<String?> getTaskDetail({required int id});
  Future<String?> getTasksStats({
    List<String>? statuses,
    bool? overdue,
    String? search,
    int? executor,
  });
  Future<ApiResponse> changeTaskStatus({
    required int id,
    required String status,
    String? comment,
    Map<String, double>? userLocation,
  });
}
