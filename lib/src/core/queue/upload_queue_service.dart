import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../data/model/queue/queue_item_model.dart';
import '../../data/model/response/api_response.dart';
import '../../data/repository/app_repository_impl.dart';
import '../setting/setup.dart' as app_setup;
import '../storage/upload_queue_store.dart';
import '../utils/dio_error_utils.dart';
import '../utils/network_error_utils.dart' as net;
import '../utils/network_utils.dart';

/// App-scoped очередь офлайн-загрузок create/edit плантации. Хранит
/// задачи на диске (переживает kill процесса), слушает восстановление
/// сети и отправляет задачи по одной по порядку постановки.
///
/// GPS/antifraud-проверка НЕ повторяется здесь — `QueueItem.userLocation`
/// и `requestBody` уже содержат снапшот, собранный на месте в момент
/// enqueue (см. detail_vm.dart/edit_vm.dart). Эта очередь только
/// переигрывает уже готовый payload, когда появляется сеть.
class UploadQueueService extends ChangeNotifier {
  UploadQueueService({
    required Connectivity connectivity,
    required AppRepositoryImpl repo,
    @visibleForTesting UploadQueueStore? store,
  })  : _connectivity = connectivity,
        _repo = repo,
        _store = store ?? UploadQueueStore.instance;

  final Connectivity _connectivity;
  final AppRepositoryImpl _repo;
  final UploadQueueStore _store;
  final _uuid = const Uuid();

  List<QueueItem> _items = [];
  List<QueueItem> get items => List.unmodifiable(_items);

  int get pendingCount => _items
      .where((i) =>
          i.status == QueueItemStatus.queued ||
          i.status == QueueItemStatus.uploading ||
          i.status == QueueItemStatus.failed)
      .length;

  /// Для баннера «Internet yo'q» на экране очереди.
  bool isOnline = true;

  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _isProcessing = false;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    final raw = await _store.readAll();
    _items = raw
        .map((e) {
          try {
            return QueueItem.fromJson(e);
          } catch (err) {
            developer
                .log('UploadQueueService: dropping corrupt queue item: $err');
            return null;
          }
        })
        .whereType<QueueItem>()
        // Отправленные (файлы уже стёрты) не храним дольше сессии: иначе
        // список копится бесконечно, а на диске лежит payload с данными фермера.
        .where((i) => i.status != QueueItemStatus.done)
        .toList();
    if (_items.length != raw.length) {
      await _persistAndNotify();
    } else {
      notifyListeners();
    }

    _connSub = _connectivity.onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online != isOnline) {
        isOnline = online;
        notifyListeners();
      }
      if (online) unawaited(processQueue());
    });

    // На случай если сеть уже есть при старте приложения — попробовать
    // сразу, не дожидаясь события смены состояния.
    isOnline = await NetworkUtils.hasInternetConnection();
    notifyListeners();
    if (isOnline) unawaited(processQueue());
  }

  Future<void> _persistAndNotify() async {
    await _store
        .writeAll(_items.map((e) => e.toJson()).toList());
    notifyListeners();
  }

  /// [id] — ключ идемпотентности онлайн-попытки (см. DetailVM), чтобы
  /// повтор из очереди ушёл с тем же ключом.
  Future<QueueItem> enqueueCreate({
    String? id,
    required int farmerId,
    String? displayLabel,
    required Map<String, dynamic> requestBody,
    Map<String, double>? userLocation,
    required List<String> imagePaths,
    Map<String, String> namedFilePaths = const {},
    String? comment,
    DateTime? collectedAt,
  }) async {
    final images = await _copyImagesToStableDir(imagePaths);
    final namedFiles = await _copyNamedFilesToStableDir(namedFilePaths);
    final item = QueueItem(
      id: id ?? _uuid.v4(),
      type: QueueItemType.createPlantation,
      farmerId: farmerId,
      displayLabel: displayLabel,
      requestBody: requestBody,
      userLocation: userLocation,
      images: images,
      namedFiles: namedFiles,
      comment: comment,
      collectedAt: collectedAt ?? DateTime.now(),
      userId: _currentUserId,
    );
    _items.add(item);
    await _persistAndNotify();
    unawaited(processQueue());
    return item;
  }

  Future<QueueItem> enqueueEdit({
    required int plantationId,
    required int farmerId,
    String? displayLabel,
    required Map<String, dynamic> requestBody,
    Map<String, double>? userLocation,
    List<String> newImagePaths = const [],
    DateTime? collectedAt,
  }) async {
    final images = await _copyImagesToStableDir(newImagePaths);
    final item = QueueItem(
      id: _uuid.v4(),
      type: QueueItemType.editPlantation,
      plantationId: plantationId,
      farmerId: farmerId,
      displayLabel: displayLabel,
      requestBody: requestBody,
      userLocation: userLocation,
      images: images,
      collectedAt: collectedAt ?? DateTime.now(),
      userId: _currentUserId,
    );
    _items.add(item);
    await _persistAndNotify();
    unawaited(processQueue());
    return item;
  }

  /// Отдельная лёгкая запись только для одного фото Edit-flow, снятого
  /// офлайн (EditVM.pickImage сейчас аплоадит немедленно; офлайн — кладёт
  /// в очередь одну фотографию, не дожидаясь общего "Сохранить").
  Future<QueueItem> enqueuePhotoOnly({
    required int plantationId,
    required int farmerId,
    String? displayLabel,
    required String imagePath,
    int? cardId,
  }) async {
    final images = await _copyImagesToStableDir([imagePath], cardId: cardId);
    final item = QueueItem(
      id: _uuid.v4(),
      type: QueueItemType.editPlantation,
      plantationId: plantationId,
      farmerId: farmerId,
      displayLabel: displayLabel,
      requestBody: const {},
      images: images,
      collectedAt: DateTime.now(),
      userId: _currentUserId,
    );
    _items.add(item);
    await _persistAndNotify();
    unawaited(processQueue());
    return item;
  }

  Future<List<QueuedImage>> _copyImagesToStableDir(
    List<String> paths, {
    int? cardId,
  }) async {
    if (paths.isEmpty) return const [];
    final result = <QueuedImage>[];
    final queueDir = (await _store.imagesDir()).path;
    for (final path in paths) {
      // Форма уже скопировала фото в каталог очереди (edit_/create_) —
      // вторая копия только плодила бы файлы, которые никто не удалит.
      if (path.startsWith(queueDir)) {
        result.add(QueuedImage(localPath: path, cardId: cardId));
        continue;
      }
      // copyToStableDir возвращает исходный путь как fallback при ошибке
      // копирования — здесь это бесполезно (тот путь мог уже исчезнуть к
      // моменту фактической отправки), поэтому такой элемент просто
      // пропускаем вместо того чтобы класть заведомо волатильный путь в
      // очередь.
      final destPath = await _store
          .copyToStableDir(path, prefix: '${result.length}_');
      if (destPath == path) {
        developer.log('UploadQueueService: skipping image $path — copy failed');
        continue;
      }
      result.add(QueuedImage(localPath: destPath, cardId: cardId));
    }
    return result;
  }

  /// deal_file/resolution_file → стабильная копия. В отличие от фото,
  /// ошибка копирования не пропускает файл молча: исходный путь
  /// оставляем — лучше попытаться отправить его, чем потерять документ.
  Future<Map<String, String>> _copyNamedFilesToStableDir(
      Map<String, String> files) async {
    final result = <String, String>{};
    for (final entry in files.entries) {
      result[entry.key] = await _store
          .copyToStableDir(entry.value, prefix: '${entry.key}_');
    }
    return result;
  }

  /// 0 — пользователь не известен (вышел или не загрузился профиль).
  int? get _currentUserId => app_setup.userId == 0 ? null : app_setup.userId;

  /// Записи другого пользователя (после форс-логаута) нельзя отправлять
  /// от имени текущего.
  bool _isForeign(QueueItem item) =>
      item.userId != null && item.userId != _currentUserId;

  bool _isSuccess(ApiResponse response) =>
      response.statusCode == 200 || response.statusCode == 201;

  Future<void> processQueue() async {
    // Без сети не пробуем: запись осталась бы failed и сама уже не ушла.
    // Вызов придёт из onConnectivityChanged, когда сеть появится.
    if (_isProcessing || !isOnline) return;
    _isProcessing = true;
    try {
      // Следующую запись берём из живого списка на каждом шаге: добавленные
      // и перезапущенные во время отправки тоже уйдут в этом же проходе.
      // Зацикливания нет: после _sendOne запись done/failed либо queued;
      // queued прерывает проход, а недосланная досылка пропускается до
      // следующего прохода ([skipped]).
      final skipped = <QueueItem>{};
      while (true) {
        final item = _items
            .where((i) =>
                (i.status == QueueItemStatus.queued ||
                    i.status == QueueItemStatus.uploading) &&
                !_isForeign(i) &&
                !skipped.contains(i))
            .firstOrNull;
        if (item == null) break;
        await _sendOne(item);
        if (item.status != QueueItemStatus.queued) continue;
        // Досылке после создания могли ответить 5xx при живой сети — она
        // не должна держать остальные записи.
        if (item.isFollowUpOnly) {
          skipped.add(item);
          continue;
        }
        // Сеть пропала — остальные тоже не уйдут, ждём её возвращения.
        break;
      }
    } finally {
      _isProcessing = false;
    }
  }

  Future<void> retryNow(String itemId) async {
    final item = _items.where((i) => i.id == itemId).firstOrNull;
    if (item == null) return;
    if (item.status == QueueItemStatus.done) return;
    item.status = QueueItemStatus.queued;
    await _persistAndNotify();
    unawaited(processQueue());
  }

  Future<void> deleteItem(String itemId) async {
    final index = _items.indexWhere((i) => i.id == itemId);
    if (index == -1) return;
    final item = _items.removeAt(index);
    await _deleteImages(item);
    await _persistAndNotify();
  }

  /// Выход из аккаунта: записи не привязаны к пользователю и после входа
  /// другого ушли бы от его имени. Запрос, уже ушедший в сеть, не отменяем.
  Future<void> clearAll() async {
    final removed = _items;
    _items = [];
    for (final item in removed) {
      await _deleteImages(item);
    }
    await _persistAndNotify();
  }

  /// После входа: записи другого пользователя (и старые без автора,
  /// оставшиеся после форс-логаута) удаляем — ни отправлять, ни
  /// показывать их новому пользователю нельзя.
  Future<void> dropOtherUsers(int uid) async {
    final removed = _items.where((i) => i.userId != uid).toList();
    if (removed.isEmpty) return;
    _items = _items.where((i) => i.userId == uid).toList();
    for (final item in removed) {
      await _deleteImages(item);
    }
    await _persistAndNotify();
  }

  Future<void> _sendOne(QueueItem item) async {
    // "uploading" — только in-memory статус для UI, не пишем на диск:
    // если процесс убьют ровно в этот момент, лучше чтобы запись осталась
    // "queued" (будет ретраена при следующем processQueue), чем застряла
    // в "uploading" навсегда без единого реального запроса в полёте.
    item.status = QueueItemStatus.uploading;
    item.attemptCount++;
    item.lastAttemptAt = DateTime.now();
    notifyListeners();

    try {
      if (item.type == QueueItemType.createPlantation) {
        await _sendCreate(item);
      } else {
        await _sendEdit(item);
      }
    } catch (e) {
      developer.log('UploadQueueService: send failed: $e');
      _markFailed(item, DioErrorUtils.messageFromAny(e));
      // Правку повторять безопасно (PATCH) — ей хватает широкой проверки;
      // создание — только если запрос точно не дошёл, иначе дубль.
      final offline = item.type == QueueItemType.editPlantation
          ? net.isNetworkError(e)
          : isNetworkError(e);
      if (offline) item.status = QueueItemStatus.queued;
    }
    // clearAll() во время отправки: запись уже удалена, не возвращаем её.
    if (!_items.contains(item)) return;
    // Фото репозиторий при обрыве сети отдаёт как 500 — если сети нет,
    // это не отказ сервера: оставляем правку в очереди до её возвращения.
    // Создание сюда не попадает: его повтор дал бы дубль.
    if (item.type == QueueItemType.editPlantation &&
        item.status == QueueItemStatus.failed &&
        !await NetworkUtils.hasInternetConnection()) {
      item.status = QueueItemStatus.queued;
    }
    if (!_items.contains(item)) return;
    await _persistAndNotify();
  }

  Future<void> _sendCreate(QueueItem item) async {
    // plantationId уже есть — плантация создана, осталась только досылка.
    if (item.plantationId == null) {
      final response = await _repo.postCreatePlantationWithImages(
        body: item.requestBody,
        image: item.images.map((i) => i.localPath).toList(),
        namedFiles: item.namedFiles.isEmpty ? null : item.namedFiles,
        // id записи стабилен между повторами — бэкенд по нему отбросит дубль.
        idempotencyKey: item.id,
      );
      if (!_isSuccess(response)) {
        _markFailed(item, _extractError(response));
        return;
      }
      // Сразу на диск, до всего остального: умрёт процесс после ответа —
      // повтор не отправит создание второй раз.
      item.plantationId = _extractCreatedId(response);
      if (item.plantationId == null) item.status = QueueItemStatus.done;
      // Лимит досылки считает только её проходы, не попытки создания.
      item.attemptCount = 0;
      if (_items.contains(item)) await _persistAndNotify();
      await _deleteImages(item);
      if (item.plantationId == null) {
        item.lastError = null;
        return;
      }
    }
    // Плантация уже создана: недосланное ждёт следующего прохода. После
    // [maxFollowUpAttempts] — failed с кнопками повтора/удаления; повтор
    // шлёт только досылку.
    if (!await sendFollowUps(item)) {
      item.status = QueueItemStatus.done;
      item.lastError = null;
    } else if (item.attemptCount >= maxFollowUpAttempts) {
      _markFailed(item, _followUpError);
    } else {
      // queued с текстом — карточка покажет кнопку повтора.
      item.status = QueueItemStatus.queued;
      item.lastError = _followUpError;
    }
  }

  static const maxFollowUpAttempts = 10;
  static const _followUpError = "Joylaşuv yoki izoh yuborilmadi";

  /// Досылка после создания: user_location (PATCH) и комментарий (POST).
  /// Отмечает в [item] сделанное; true — что-то стоит повторить позже.
  @visibleForTesting
  Future<bool> sendFollowUps(QueueItem item) async {
    final id = item.plantationId!;
    var pending = false;

    final loc = item.userLocation;
    final lat = loc?['latitude'];
    final lng = loc?['longitude'];
    if (loc != null && (lat == null || lng == null)) {
      item.locationDone = true;
      developer.log('UploadQueueService: location for $id malformed: $loc');
    } else if (lat != null && lng != null && !item.locationDone) {
      final code = await _repo.sendUserLocation(
        plantationId: id,
        latitude: lat,
        longitude: lng,
        idempotencyKey: '${item.id}-loc',
      );
      // Повтор PATCH безопасен (максимум лишняя строка в истории точек):
      // повторяем при сбое сети, 5xx, 408 и 429. Прочие 4xx не пройдут и
      // при повторе.
      if (code == null || code >= 500 || code == 408 || code == 429) {
        pending = true;
      } else {
        item.locationDone = true;
        if (code != 200 && code != 201) {
          developer.log('UploadQueueService: location for $id dropped: $code');
        }
      }
    }

    final comment = item.comment;
    if (comment != null && comment.isNotEmpty && !item.commentDone) {
      final resp = await _repo.addPlantationComment(
        plantationId: id,
        body: comment,
      );
      final error = resp.error;
      // Повтор POST создал бы второй комментарий — повторяем, только если
      // запрос точно не дошёл до сервера.
      if (!_isSuccess(resp) && error != null && isNetworkError(error)) {
        pending = true;
      } else {
        item.commentDone = true;
        if (!_isSuccess(resp)) {
          developer.log(
              'UploadQueueService: comment for $id dropped: ${resp.statusCode}');
        }
      }
    }
    return pending;
  }

  /// Онлайн-флоу DetailVM: плантация уже создана, досылаем сразу; что не
  /// ушло — кладём в очередь (create-запись с plantationId) до успеха.
  Future<void> sendFollowUpsOrEnqueue({
    required String id,
    required int plantationId,
    required int farmerId,
    Map<String, double>? userLocation,
    String? comment,
  }) async {
    final item = QueueItem(
      id: id,
      type: QueueItemType.createPlantation,
      plantationId: plantationId,
      farmerId: farmerId,
      requestBody: const {},
      userLocation: userLocation,
      comment: comment,
      collectedAt: DateTime.now(),
      userId: _currentUserId,
    );
    // Вызывается без await (DetailVM) — ошибка не должна уйти в зону.
    try {
      if (!await sendFollowUps(item)) return;
      _items.add(item);
      await _persistAndNotify();
      unawaited(processQueue());
    } catch (e) {
      developer.log('UploadQueueService: follow-ups for $plantationId: $e');
    }
  }

  Future<void> _sendEdit(QueueItem item) async {
    // requestBody может быть пустым для photo-only записей (см.
    // enqueuePhotoOnly) — тогда PATCH пропускается, грузятся только фото.
    if (item.requestBody.isNotEmpty) {
      final response = await _repo.editPlantation(
        id: item.plantationId!,
        body: item.requestBody,
      );
      if (!_isSuccess(response)) {
        _markFailed(item, _extractError(response));
        return;
      }
    }

    var allUploaded = true;
    for (final (index, img) in item.images.indexed) {
      if (img.uploaded) continue;
      final resp = await _repo.postPlantationImage(
        id: item.plantationId!,
        filePath: img.localPath,
        // Индекс в сохранённом списке не меняется между повторами.
        idempotencyKey: '${item.id}-img-$index',
      );
      if (_isSuccess(resp)) {
        img.uploaded = true;
      } else {
        allUploaded = false;
      }
    }

    if (allUploaded) {
      item.status = QueueItemStatus.done;
      item.lastError = null;
      await _deleteImages(item);
    } else {
      _markFailed(item, 'Baʼzi rasmlarni yuklab bölmadi');
    }
  }

  /// Соединение не установлено (Dio даёт connectionError/connectionTimeout
  /// только на этапе connect) — запрос точно не дошёл, повторится сам.
  /// Таймаут ответа и обрыв посреди запроса (unknown + SocketException)
  /// сюда не входят: сервер мог уже создать плантацию, автоповтор дал бы
  /// дубль — такой случай решает пользователь. Тем же правилом DetailVM
  /// решает, класть ли упавшее создание в очередь.
  static bool isNetworkError(Object e) =>
      e is DioException &&
      e.response == null &&
      (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout);

  void _markFailed(QueueItem item, String? error) {
    item.status = QueueItemStatus.failed;
    item.lastError = error;
  }

  /// Готовая фраза бэкенда или общий текст по коду. Сырую map/HTML и
  /// текст исключения, который репозиторий кладёт в message при сбое сети,
  /// пользователю не показываем.
  String _extractError(ApiResponse response) {
    final code = response.statusCode;
    // Тело 401 — служебный текст бэкенда или Dio. 403 — отказ в правах,
    // перевход не поможет: показываем причину от бэка.
    if (code == 401) return "Ruxsat yöq. Qayta kiring.";
    final data = response.data;
    if (data is Map) {
      for (final key in const ['message', 'detail', 'error']) {
        final v = data[key];
        if (v is String && v.trim().isNotEmpty) {
          return isRawError(v)
              ? "Yuborib bölmadi. Internet aloqasini tekşiring."
              : v.trim();
        }
      }
      for (final v in data.values) {
        if (v is List && v.isNotEmpty && v.first is String) {
          return v.first as String;
        }
      }
    }
    if (code == 403) return "Sizga ruxsat berilmagan.";
    if (code >= 500) return "Serverda xatolik yuz berdi.";
    return "Yuborib bölmadi (kod $code).";
  }

  // Английский служебный текст Dio/dart:io (SocketException, «Connection
  // refused», «Failed host lookup», «timed out»…) или HTML-страница ошибки.
  static final _rawMarkers = RegExp(
      r'^\s*<|unexpected error|exception|connection (?:error|refused|reset|closed|timed)'
      r'|host lookup|timed out|timeout|socket|handshake|os error|errno',
      caseSensitive: false);

  @visibleForTesting
  static bool isRawError(String m) => _rawMarkers.hasMatch(m);

  int? _extractCreatedId(ApiResponse response) {
    final data = response.data;
    if (data is Map) {
      final id = data['id'];
      if (id is int) return id;
    }
    return null;
  }

  Future<void> _deleteImages(QueueItem item) async {
    // namedFiles при неудачном копировании хранят исходный путь
    // пользователя — удаляем только наши копии из каталога очереди.
    final queueDir = (await _store.imagesDir()).path;
    final paths = [
      ...item.images.map((i) => i.localPath),
      ...item.namedFiles.values.where((p) => p.startsWith(queueDir)),
    ];
    for (final path in paths) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } catch (e) {
        developer.log('UploadQueueService: failed to delete image: $e');
      }
    }
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }
}
