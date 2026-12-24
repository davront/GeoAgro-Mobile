import 'package:flutter/material.dart';

import '../../../design_system/components/banners.dart';
import '../../../localization/app_strings.dart';
import '../../data/repository/app_repository_impl.dart';
import '../server/api/api.dart';
import 'dio_error_utils.dart';

/// Экран одного объекта открываем, только если бэк его отдал: [load] —
/// тот же запрос, что делает экран. null или ошибка — экран не открываем,
/// а показываем баннер с причиной (текст бэка, иначе свой по коду).
/// [noAccessText] — свой текст на 403/404 для этого экрана.
Future<bool> checkBeforeOpen(
  BuildContext context,
  Future<Object?> Function() load, {
  String? noAccessText,
}) async {
  AppRepositoryImpl.lastErrorMessage = null;
  String? reason;
  try {
    if (await load() != null) return true;
  } catch (e) {
    reason = DioErrorUtils.messageFromAny(e);
  }
  if (!context.mounted) return false;
  final failure = ApiService.lastFailure;
  reason = AppRepositoryImpl.lastErrorMessage ??
      reason ??
      switch (failure?.status) {
        403 || 404 => noAccessText ?? AppStrings.noAccess,
        0 || null => AppStrings.networkError,
        _ => AppStrings.serverError,
      };
  AppSnackBar.show(context, message: reason, type: AppBannerType.error);
  return false;
}
