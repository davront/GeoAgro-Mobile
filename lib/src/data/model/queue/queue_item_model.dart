enum QueueItemType {
  createPlantation,
  editPlantation;

  static QueueItemType fromName(String? name) => QueueItemType.values
      .firstWhere((e) => e.name == name, orElse: () => createPlantation);
}

enum QueueItemStatus {
  queued,
  uploading,
  failed,
  done;

  static QueueItemStatus fromName(String? name) => QueueItemStatus.values
      .firstWhere((e) => e.name == name, orElse: () => queued);
}

/// Одна фотография в очереди: путь уже скопирован в стабильную
/// app-owned директорию (см. `UploadQueueStore.imagesDir`), не временный
/// путь от image_picker.
class QueuedImage {
  final String localPath;
  final int? cardId;
  bool uploaded;

  QueuedImage({
    required this.localPath,
    this.cardId,
    this.uploaded = false,
  });

  factory QueuedImage.fromJson(Map<String, dynamic> json) => QueuedImage(
        localPath: json["local_path"] as String,
        cardId: json["card_id"] as int?,
        uploaded: json["uploaded"] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        "local_path": localPath,
        "card_id": cardId,
        "uploaded": uploaded,
      };
}

/// Конверт офлайн-очереди create/edit плантации. `requestBody` — уже
/// готовое тело запроса (Garden.toJson() для create, _buildPatchBody()
/// для edit), собранное и провалидированное (включая fail-closed
/// geo-проверку) в момент постановки в очередь, на месте. `userLocation`
/// хранится отдельно для create — эндпоинт создания игнорирует
/// user_location в multipart body, точка досылается отдельным PATCH
/// после успешного создания (см. `UploadQueueService.sendFollowUps`).
/// `namedFiles` (deal_file/resolution_file → стабильный путь) и
/// `comment` — только для create: файлы уходят в тот же multipart, а
/// комментарий досылается отдельным POST после создания, как в онлайн-флоу.
///
/// Create-запись с `plantationId` — плантация уже создана, осталась досылка:
/// запись живёт в очереди, пока `locationDone`/`commentDone` не станут true
/// (отправлено или брошено без шанса на успех). Так же досылку, упавшую в
/// онлайн-флоу, DetailVM кладёт в очередь (см. `sendFollowUpsOrEnqueue`).
class QueueItem {
  final String id;
  final QueueItemType type;
  QueueItemStatus status;
  int? plantationId;
  final int farmerId;
  final String? displayLabel;
  final Map<String, dynamic> requestBody;
  final Map<String, double>? userLocation;
  final List<QueuedImage> images;
  final Map<String, String> namedFiles;
  final String? comment;
  bool locationDone;
  bool commentDone;
  final DateTime collectedAt;
  /// Автор записи; null — записи до появления поля. Чужие не отправляются.
  final int? userId;
  int attemptCount;
  String? lastError;
  DateTime? lastAttemptAt;

  /// Плантация уже создана, осталась только досылка точки/комментария.
  bool get isFollowUpOnly =>
      type == QueueItemType.createPlantation && plantationId != null;

  QueueItem({
    required this.id,
    required this.type,
    this.status = QueueItemStatus.queued,
    this.plantationId,
    required this.farmerId,
    this.displayLabel,
    required this.requestBody,
    this.userLocation,
    this.images = const [],
    this.namedFiles = const {},
    this.comment,
    this.locationDone = false,
    this.commentDone = false,
    required this.collectedAt,
    this.userId,
    this.attemptCount = 0,
    this.lastError,
    this.lastAttemptAt,
  });

  factory QueueItem.fromJson(Map<String, dynamic> json) => QueueItem(
        id: json["id"] as String,
        type: QueueItemType.fromName(json["type"] as String?),
        status: QueueItemStatus.fromName(json["status"] as String?),
        plantationId: json["plantation_id"] as int?,
        farmerId: json["farmer_id"] as int? ?? 0,
        displayLabel: json["display_label"] as String?,
        requestBody:
            Map<String, dynamic>.from(json["request_body"] as Map? ?? {}),
        userLocation: json["user_location"] == null
            ? null
            : Map<String, double>.from(
                (json["user_location"] as Map).map(
                  (k, v) => MapEntry(k as String, (v as num).toDouble()),
                ),
              ),
        images: (json["images"] as List<dynamic>? ?? [])
            .map((e) => QueuedImage.fromJson(e as Map<String, dynamic>))
            .toList(),
        namedFiles: Map<String, String>.from(json["named_files"] as Map? ?? {}),
        comment: json["comment"] as String?,
        locationDone: json["location_done"] as bool? ?? false,
        commentDone: json["comment_done"] as bool? ?? false,
        collectedAt: DateTime.parse(json["collected_at"] as String),
        userId: json["user_id"] as int?,
        attemptCount: json["attempt_count"] as int? ?? 0,
        lastError: json["last_error"] as String?,
        lastAttemptAt: json["last_attempt_at"] == null
            ? null
            : DateTime.parse(json["last_attempt_at"] as String),
      );

  Map<String, dynamic> toJson() => {
        "id": id,
        "type": type.name,
        // uploading — только in-memory: после kill запись должна быть queued.
        "status": (status == QueueItemStatus.uploading
                ? QueueItemStatus.queued
                : status)
            .name,
        "plantation_id": plantationId,
        "farmer_id": farmerId,
        "display_label": displayLabel,
        "request_body": requestBody,
        "user_location": userLocation,
        "images": images.map((e) => e.toJson()).toList(),
        "named_files": namedFiles,
        "comment": comment,
        "location_done": locationDone,
        "comment_done": commentDone,
        "collected_at": collectedAt.toIso8601String(),
        "user_id": userId,
        "attempt_count": attemptCount,
        "last_error": lastError,
        "last_attempt_at": lastAttemptAt?.toIso8601String(),
      };
}
