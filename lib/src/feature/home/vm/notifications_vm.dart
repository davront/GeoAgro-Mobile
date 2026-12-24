import 'dart:convert';

import 'package:flutter/material.dart';
import '../../../core/utils/dio_error_utils.dart';
import '../../../core/widgets/load_error_banner.dart';
import '../../../data/repository/app_repository_impl.dart';

import '../../../data/model/notification/notification_models.dart';

/// Список уведомлений. [errorMessage] — только ошибка загрузки списка;
/// действия (прочитать, удалить) возвращают false, сообщение показывает экран.
class NotificationsVm extends ChangeNotifier with LoadErrorSeq {
  final AppRepositoryImpl _repo;

  NotificationsVm(this._repo);

  final List<NotificationItem> notifications = [];
  bool isLoading = false;
  bool isFetchingMore = false;
  String? errorMessage;
  int limit = 20;
  int offset = 0;
  bool hasMore = true;
  int unreadCount = 0;

  /// Удалены локально, ждут конца окна отмены: в ответе сервера они ещё есть.
  final Set<int> _pendingDelete = {};

  bool _visible(NotificationItem e) => !_pendingDelete.contains(e.id);

  /// Первая страница. Старый список виден, пока не придёт новый.
  Future<void> refresh() async {
    errorMessage = null;
    isLoading = true;
    notifyListeners();

    try {
      final data = await _repo.getNotifications(limit: limit, offset: 0);
      if (data == null) {
        errorMessage = AppRepositoryImpl.lastErrorMessage ??
            "Server bilan boğliq xatolik yuzaga keldi.";
      } else {
        final resp = NotificationsResponse.fromJson(
            jsonDecode(data) as Map<String, dynamic>);
        notifications
          ..clear()
          ..addAll(resp.notifications.where(_visible));
        unreadCount = resp.unreadCount -
            resp.notifications.where((e) => !_visible(e) && !e.isRead).length;
        hasMore = resp.hasMore;
        offset = resp.notifications.length;
      }
    } catch (e) {
      errorMessage = DioErrorUtils.messageFromAny(e);
    } finally {
      if (errorMessage != null) errorSeq++;
      isLoading = false;
      notifyListeners();
    }
  }

  /// Следующая страница. false — не загрузилась.
  Future<bool> fetchMore() async {
    if (!hasMore || isFetchingMore) return true;
    isFetchingMore = true;
    notifyListeners();
    try {
      final data = await _repo.getNotifications(limit: limit, offset: offset);
      if (data == null) return false;
      final resp = NotificationsResponse.fromJson(
          jsonDecode(data) as Map<String, dynamic>);
      notifications.addAll(resp.notifications.where(_visible));
      hasMore = resp.hasMore;
      offset += resp.notifications.length;
      return true;
    } catch (_) {
      return false;
    } finally {
      isFetchingMore = false;
      notifyListeners();
    }
  }

  NotificationItem _asRead(NotificationItem item) => NotificationItem(
        id: item.id,
        type: item.type,
        typeDisplay: item.typeDisplay,
        title: item.title,
        message: item.message,
        priority: item.priority,
        isRead: true,
        createdAt: item.createdAt,
        readAt: item.readAt ?? DateTime.now(),
        plantationId: item.plantationId,
        extraData: item.extraData,
        timeAgo: item.timeAgo,
      );

  Future<bool> markAllAsRead() async {
    final data = await _repo.markNotificationsAsRead(markAll: true);
    if (data == null) return false;
    for (var i = 0; i < notifications.length; i++) {
      notifications[i] = _asRead(notifications[i]);
    }
    unreadCount = 0;
    notifyListeners();
    return true;
  }

  Future<bool> markAsRead(int id) async {
    final data = await _repo.markNotificationAsRead(id: id);
    if (data == null) return false;
    final idx = notifications.indexWhere((e) => e.id == id);
    if (idx != -1 && !notifications[idx].isRead) {
      notifications[idx] = _asRead(notifications[idx]);
      unreadCount = (unreadCount - 1).clamp(0, 1 << 31);
      notifyListeners();
    }
    return true;
  }

  /// Убирает уведомление из списка сразу (для «Bekor qilish»). Возвращает
  /// позицию, по которой его можно вернуть через [restore].
  int removeLocal(NotificationItem item) {
    final idx = notifications.indexWhere((e) => e.id == item.id);
    if (idx == -1) return -1;
    notifications.removeAt(idx);
    _pendingDelete.add(item.id);
    if (!item.isRead) unreadCount = (unreadCount - 1).clamp(0, 1 << 31);
    notifyListeners();
    return idx;
  }

  void restore(NotificationItem item, int index) {
    _pendingDelete.remove(item.id);
    if (index < 0 || notifications.any((e) => e.id == item.id)) return;
    notifications.insert(index.clamp(0, notifications.length), item);
    if (!item.isRead) unreadCount++;
    notifyListeners();
  }

  /// Удаление на сервере. false — не удалилось.
  Future<bool> delete(int id) async {
    final data = await _repo.deleteNotification(id: id);
    _pendingDelete.remove(id);
    // Оно было среди загруженных: на сервере список сдвинулся на одну
    // позицию, иначе fetchMore пропустил бы следующее уведомление.
    if (data != null && offset > 0) offset--;
    return data != null;
  }

  /// Загрузить счетчик непрочитанных уведомлений
  Future<void> loadUnreadCount() async {
    try {
      final data = await _repo.getUnreadNotificationsCount();
      if (data != null) {
        final jsonData = jsonDecode(data) as Map<String, dynamic>;
        unreadCount = jsonData['unread_count'] as int? ?? 0;
        notifyListeners();
      }
    } catch (e) {
      // Счётчик не критичен: бейдж просто не обновится.
    }
  }
}
