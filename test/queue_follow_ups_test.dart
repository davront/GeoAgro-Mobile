import 'dart:io';

import 'package:agro_employee_public/src/core/queue/upload_queue_service.dart';
import 'package:agro_employee_public/src/core/storage/upload_queue_store.dart';
import 'package:agro_employee_public/src/data/model/queue/queue_item_model.dart';
import 'package:agro_employee_public/src/data/model/response/api_response.dart';
import 'package:agro_employee_public/src/data/repository/app_repository_impl.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ответы задаёт тест: по одному на вызов, по порядку; кончились — 200/201.
class _FakeRepo implements AppRepositoryImpl {
  _FakeRepo(this.store);
  final _FakeStore store;

  final locationCodes = <int?>[];
  final comments = <ApiResponse>[];
  final locationKeys = <String?>[];
  int createCalls = 0;
  int editCalls = 0;
  Object? createError;
  int commentCalls = 0;
  /// Снимок диска в момент первой досылки.
  List<Map<String, dynamic>>? diskAtFollowUp;

  @override
  Future<ApiResponse> postCreatePlantationWithImages(
      {required Map<String, dynamic> body,
      required List<String> image,
      Map<String, String>? namedFiles,
      String? idempotencyKey}) async {
    createCalls++;
    if (createError case final e?) throw e;
    return ApiResponse(statusCode: 201, data: {'id': 7});
  }

  @override
  Future<ApiResponse> editPlantation(
      {required int id, required Map<String, dynamic> body}) async {
    editCalls++;
    return ApiResponse(statusCode: 200, data: null);
  }

  @override
  Future<int?> sendUserLocation({
    required int plantationId,
    required double latitude,
    required double longitude,
    String? idempotencyKey,
  }) async {
    diskAtFollowUp ??= store.last;
    locationKeys.add(idempotencyKey);
    return locationCodes.isEmpty ? 200 : locationCodes.removeAt(0);
  }

  @override
  Future<ApiResponse> addPlantationComment(
      {required int plantationId,
      required String body,
      bool isModeration = false}) async {
    commentCalls++;
    return comments.isEmpty
        ? ApiResponse(statusCode: 201, data: null)
        : comments.removeAt(0);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStore implements UploadQueueStore {
  List<Map<String, dynamic>>? last;
  int writes = 0;

  @override
  Future<void> writeAll(List<Map<String, dynamic>> items) async {
    writes++;
    last = items;
  }

  @override
  Future<Directory> imagesDir() async => Directory.systemTemp;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _req = RequestOptions(path: '/x');
final _offline = DioException(
    requestOptions: _req, type: DioExceptionType.connectionError);

QueueItem _item() => QueueItem(
      id: 'q1',
      type: QueueItemType.createPlantation,
      plantationId: 7,
      farmerId: 1,
      requestBody: const {},
      userLocation: const {'latitude': 41.0, 'longitude': 69.0},
      comment: 'izoh',
      collectedAt: DateTime(2026, 12, 18),
    );

// Фейки отвечают микрозадачами — один тик таймера дожидается прохода.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late _FakeStore store;
  late _FakeRepo repo;
  late UploadQueueService queue;

  setUp(() {
    store = _FakeStore();
    repo = _FakeRepo(store);
    queue = UploadQueueService(
        connectivity: Connectivity(), repo: repo, store: store);
  });

  test('точка: сеть/5xx/408/429 — повтор, прочие 4xx — бросаем', () async {
    for (final code in [null, 500, 503, 408, 429]) {
      final it = _item()..commentDone = true;
      repo.locationCodes.add(code);
      expect(await queue.sendFollowUps(it), isTrue, reason: '$code');
      expect(it.locationDone, isFalse, reason: '$code');
    }
    for (final code in [200, 400, 404]) {
      final it = _item()..commentDone = true;
      repo.locationCodes.add(code);
      expect(await queue.sendFollowUps(it), isFalse, reason: '$code');
      expect(it.locationDone, isTrue, reason: '$code');
    }
    expect(repo.locationKeys.toSet(), {'q1-loc'});
  });

  test('комментарий: повтор только если запрос не дошёл', () async {
    final it = _item()..locationDone = true;
    repo.comments.add(ApiResponse(statusCode: 500, data: null, error: _offline));
    expect(await queue.sendFollowUps(it), isTrue);
    expect(it.commentDone, isFalse);

    // 500 от сервера — комментарий мог сохраниться, повтор дал бы дубль.
    final restored = QueueItem.fromJson(it.toJson());
    repo.comments.add(ApiResponse(statusCode: 500, data: null));
    expect(await queue.sendFollowUps(restored), isFalse);
    expect(restored.commentDone, isTrue);
    expect(await queue.sendFollowUps(restored), isFalse);
    expect(repo.commentCalls, 2);
  });

  test('онлайн-досылка: в очередь только при неудаче, создание не повторяется',
      () async {
    await queue.sendFollowUpsOrEnqueue(
        id: 'ok', plantationId: 7, farmerId: 1, comment: 'izoh');
    expect(queue.items, isEmpty);
    expect(store.writes, 0);

    repo.comments.add(ApiResponse(statusCode: 500, data: null, error: _offline));
    await queue.sendFollowUpsOrEnqueue(
        id: 'q1', plantationId: 7, farmerId: 1, comment: 'izoh');
    await _settle();
    // Повтор из очереди дослал комментарий и не трогал создание.
    expect(queue.items.single.status, QueueItemStatus.done);
    expect(repo.commentCalls, 3);
    expect(repo.createCalls, 0);
  });

  test('plantationId на диске до досылки', () async {
    await queue.enqueueCreate(
      id: 'c1',
      farmerId: 1,
      requestBody: const {'district': '8'},
      userLocation: const {'latitude': 41.0, 'longitude': 69.0},
      imagePaths: const [],
    );
    await _settle();
    expect(repo.createCalls, 1);
    expect(repo.diskAtFollowUp!.single['plantation_id'], 7);
    expect(queue.items.single.status, QueueItemStatus.done);
  });

  test('после лимита попыток досылка — failed с текстом', () async {
    repo.locationCodes.addAll([503, 503, 503]);
    await queue.sendFollowUpsOrEnqueue(
      id: 'q1',
      plantationId: 7,
      farmerId: 1,
      userLocation: const {'latitude': 41.0, 'longitude': 69.0},
    );
    await _settle();
    final it = queue.items.single;
    expect(it.status, QueueItemStatus.queued);
    expect(it.lastError, isNotNull);

    it.attemptCount = UploadQueueService.maxFollowUpAttempts - 1;
    await queue.processQueue();
    expect(it.status, QueueItemStatus.failed);
    expect(it.lastError, isNotNull);
    expect(repo.createCalls, 0);
  });

  test('лимит досылки не считает попытки создания', () async {
    queue.isOnline = false;
    await queue.enqueueCreate(
      id: 'c1',
      farmerId: 1,
      requestBody: const {},
      userLocation: const {'latitude': 41.0, 'longitude': 69.0},
      imagePaths: const [],
    );
    queue.items.single.attemptCount = 12;
    repo.locationCodes.add(503);
    queue.isOnline = true;
    await queue.processQueue();
    expect(queue.items.single.status, QueueItemStatus.queued);
    expect(queue.items.single.attemptCount, 0);
  });

  test('недосланная досылка не держит проход, обрыв сети на создании — держит',
      () async {
    queue.isOnline = false;
    repo.locationCodes.addAll([503, 503]);
    await queue.sendFollowUpsOrEnqueue(
      id: 'f1',
      plantationId: 7,
      farmerId: 1,
      userLocation: const {'latitude': 41.0, 'longitude': 69.0},
    );
    await queue.enqueueEdit(
        plantationId: 7, farmerId: 1, requestBody: const {'name': 'x'});
    queue.isOnline = true;
    await queue.processQueue();
    expect(queue.items.first.status, QueueItemStatus.queued);
    expect(repo.editCalls, 1);
  });

  test('обрыв сети на создании останавливает проход', () async {
    queue.isOnline = false;
    repo.createError = _offline;
    await queue.enqueueCreate(
        id: 'c1', farmerId: 1, requestBody: const {}, imagePaths: const []);
    await queue.enqueueEdit(
        plantationId: 7, farmerId: 1, requestBody: const {'name': 'x'});
    queue.isOnline = true;
    await queue.processQueue();
    expect(queue.items.first.status, QueueItemStatus.queued);
    expect(repo.editCalls, 0);
  });
}
