import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../design_system/components/banners.dart';
import '../../../design_system/tokens/adaptive_colors.dart';
import '../../../localization/app_strings.dart';
import '../../data/repository/app_repository_impl.dart';
import '../routes/app_route_names.dart';
import '../server/api/api.dart';
import '../server/api/api_failure.dart';
import 'dio_error_utils.dart';

/// Сколько ждём ответ перед открытием экрана: у Dio таймауты по 2 минуты,
/// столько держать пользователя под спиннером нельзя.
const checkBeforeOpenTimeout = Duration(seconds: 20);

/// Экран одного объекта открываем, только если бэк его отдал: [load] —
/// тот же запрос, что делает экран. Пока ждём — спиннер поверх экрана.
/// null, ошибка или таймаут — экран не открываем, а показываем баннер с
/// причиной (текст бэка, иначе свой по коду). [noAccessText] — свой текст
/// на 403/404, [notFoundText] — только на 404.
Future<bool> checkBeforeOpen(
  BuildContext context,
  Future<Object?> Function() load, {
  String? noAccessText,
  String? notFoundText,
}) async {
  AppRepositoryImpl.lastErrorMessage = null;
  // Иначе после спиннера фокус вернётся в поле поиска и всплывёт клавиатура.
  FocusManager.instance.primaryFocus?.unfocus();
  // Своим маршрутом, а не showDialog: так его всегда можно снять — и после
  // исключения, и когда экран под ним уже закрыт.
  final nav = Navigator.maybeOf(context, rootNavigator: true);
  final spinner = nav == null
      ? null
      : DialogRoute<void>(
          context: context,
          barrierDismissible: false,
          barrierColor: Colors.black12,
          builder: (c) => PopScope(
            canPop: false,
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: AppStrings.loading,
                valueColor: AlwaysStoppedAnimation(c.colors.accent),
              ),
            ),
          ),
        );
  if (spinner != null) nav!.push(spinner);

  ApiFailure? failure;
  String? reason;
  try {
    if (await load().timeout(checkBeforeOpenTimeout) != null) return true;
    // Причину читаем сразу: параллельный запрос мог бы её подменить.
    failure = ApiService.lastFailure;
    // Текст бэка, но не общий по коду: на 403/404 ниже — свой текст экрана.
    reason = failure != null
        ? failure.message
        : AppRepositoryImpl.lastErrorMessage;
  } on TimeoutException {
    reason = AppStrings.networkError;
  } catch (e) {
    failure = ApiService.lastFailure;
    reason = AppRepositoryImpl.lastErrorMessage ??
        DioErrorUtils.messageFromAny(e);
  } finally {
    if (spinner != null && spinner.isActive) nav!.removeRoute(spinner);
  }
  if (!context.mounted) return false;
  reason ??= switch (failure?.status) {
    404 when notFoundText != null => notFoundText,
    403 || 404 => noAccessText ?? AppStrings.noAccess,
    0 || null => AppStrings.networkError,
    _ => AppStrings.serverError,
  };
  AppSnackBar.show(context, message: reason, type: AppBannerType.error);
  return false;
}

/// Идёт проверка перед открытием — повторный тап игнорируем. Одна на всё
/// приложение: пока ждём ответ, второй экран не открываем. Снимается через
/// кадр после push — до этого новый экран ещё не накрыл карточку.
bool _checking = false;

/// [checkBeforeOpen], затем push [location]. null — экран не открыли
/// (или он закрылся без результата). [onClosed] — только если экран
/// открывали: после его закрытия.
Future<T?> pushIfLoaded<T>(
  BuildContext context,
  String location,
  Future<Object?> Function() load, {
  Object? extra,
  String? noAccessText,
  String? notFoundText,
  VoidCallback? onClosed,
}) async {
  if (_checking) return null;
  _checking = true;
  final bool ok;
  try {
    ok = await checkBeforeOpen(context, load,
        noAccessText: noAccessText, notFoundText: notFoundText);
  } catch (_) {
    _checking = false;
    rethrow;
  }
  if (!ok || !context.mounted) {
    _checking = false;
    return null;
  }
  // До push: сбросится, даже если push бросит.
  WidgetsBinding.instance.addPostFrameCallback((_) => _checking = false);
  final result = context.push<T>(location, extra: extra);
  return onClosed == null ? result : result.whenComplete(onClosed);
}

/// Экран плантации [route] (деталь, правка joyida / masofadan): все они
/// грузят деталь плантации — её и проверяем.
Future<T?> pushPlantation<T>(BuildContext context, String route, int id,
        {VoidCallback? onClosed}) =>
    pushIfLoaded<T>(
      context,
      "${AppRouteNames.home}$route",
      () => AppRepositoryImpl().getPlantationDetail(id: id),
      extra: id,
      onClosed: onClosed,
    );
