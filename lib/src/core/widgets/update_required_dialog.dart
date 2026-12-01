import 'dart:io';

import 'package:android_intent_plus/android_intent.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';

const _apkChannel = MethodChannel('uz.geoagro.mobile/apk');

class UpdateRequiredDialog extends StatefulWidget {
  /// Диалог сейчас на экране — VersionCheckService не покажет второй.
  /// Сбрасывается в dispose: диалог убирает навигация (go(login) при
  /// разлогине), и после входа он должен показаться снова.
  static bool isOpen = false;

  final String currentVersion;
  final String requiredVersion;
  final String downloadUrl;

  /// SHA-256 APK (hex) из Remote Config `apk_sha256`. Задан — файл
  /// сверяется, не 64 hex — не ставим. Пусто — ставим без сверки: диалог
  /// обязательный, и незаведённый ключ не должен запереть всех
  /// пользователей. Хеш защищает от подмены файла на хосте, но не ссылки:
  /// он приходит из того же Remote Config, что и [downloadUrl]. Подпись
  /// чужим ключом поверх установленного приложения Android не поставит.
  final String sha256;

  const UpdateRequiredDialog({
    super.key,
    required this.currentVersion,
    required this.requiredVersion,
    required this.downloadUrl,
    required this.sha256,
  });

  @override
  State<UpdateRequiredDialog> createState() => _UpdateRequiredDialogState();
}

class _UpdateRequiredDialogState extends State<UpdateRequiredDialog> {
  bool _isDownloading = false;
  double _progress = 0;
  String? _error;

  @override
  void dispose() {
    UpdateRequiredDialog.isOpen = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final caption = AppTypography.secondary(context);
    final fill = c.dialogFieldFill;
    Widget versionRow(String label, String version, Color color) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // textTertiary на dialogFieldFill в тёмной теме — 3,96:1.
            Text(label, style: caption.copyWith(color: c.textSecondary)),
            Text(
              "v$version",
              style: caption.copyWith(fontWeight: FontWeight.w600, color: color),
            ),
          ],
        );

    // Форма, цвета и заголовок — из dialogTheme.
    return PopScope(
      canPop: false, // Запрещаем закрытие диалога
      child: AlertDialog(
        icon: Icon(Icons.system_update_rounded, color: c.accent),
        title: const Text(AppStrings.updateTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.updateMessage,
              style: AppTypography.secondary(context)
                  .copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.ms),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(AppRadii.input),
              ),
              child: Column(
                children: [
                  // Красный на этой заливке в тёмной теме — 4,0:1.
                  versionRow(AppStrings.updateCurrentVersion,
                      widget.currentVersion, c.textPrimary),
                  const SizedBox(height: AppSpacing.xs),
                  versionRow(AppStrings.updateRequiredVersion,
                      widget.requiredVersion, c.accent),
                ],
              ),
            ),
            if (_isDownloading) ...[
              const SizedBox(height: AppSpacing.md),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.full),
                child: LinearProgressIndicator(
                  value: _progress > 0 ? _progress : null,
                  minHeight: 6,
                  backgroundColor: fill,
                  color: c.accent,
                ),
              ),
              // Размер неизвестен — полоса бегает, «0%» под ней не пишем.
              if (_progress > 0) ...[
                const SizedBox(height: AppSpacing.xs + 2),
                Text(
                  "${(_progress * 100).toStringAsFixed(0)}%",
                  style: caption.copyWith(color: c.textTertiary),
                ),
              ],
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.ms),
              Semantics(
                liveRegion: true,
                child: Text(_error!, style: caption.copyWith(color: c.error)),
              ),
            ],
          ],
        ),
        // Обновления обязательные: без «Keyinroq», закрыть диалог нельзя.
        actions: [
          FilledButton(
            onPressed: _isDownloading ? null : _downloadAndInstall,
            child: Text(
                _isDownloading ? AppStrings.loading : AppStrings.updateButton),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadAndInstall() async {
    // APK ставится из этой ссылки — только https, сверка хеша (если задан)
    // и пакета. ponytail: хост ссылки не ограничен — allowlist
    // `Uri.parse(url).host == <const>`, когда будет известен реальный хост.
    if (Uri.tryParse(widget.downloadUrl)?.scheme != 'https') {
      setState(() => _error = AppStrings.updateNoLink);
      return;
    }
    final expected = widget.sha256.trim().toLowerCase();
    if (expected.isNotEmpty && !RegExp(r'^[0-9a-f]{64}$').hasMatch(expected)) {
      setState(() => _error = AppStrings.updateNoChecksum);
      return;
    }

    setState(() {
      _isDownloading = true;
      _progress = 0;
      _error = null;
    });

    try {
      final dir = await getTemporaryDirectory();
      final savePath = "${dir.path}/geoagro_update.apk";

      // Без таймаутов подвисшая связь держала бы обязательный диалог
      // в «Yuklanmoqda…» до перезапуска.
      await Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 60),
      )).download(
        widget.downloadUrl,
        savePath,
        onReceiveProgress: (received, total) {
          if (total <= 0 || !mounted) return;
          setState(() => _progress = received / total);
        },
      );

      if (!mounted) return;

      final file = File(savePath);
      // Хеш приходит из того же Remote Config, что и ссылка, — поэтому ещё
      // и пакет APK должен быть нашим (MainActivity.kt).
      if ((expected.isNotEmpty &&
              (await crypto.sha256.bind(file.openRead()).first).toString() !=
                  expected) ||
          await _isOwnPackage(savePath) == false) {
        await file.delete().catchError((_) => file);
        if (mounted) {
          setState(() {
            _isDownloading = false;
            _error = AppStrings.updateFileCorrupted;
          });
        }
        return;
      }
      if (!mounted) return;

      final result = await OpenFilex.open(savePath);
      // Установщик могли отменить — кнопка снова должна работать,
      // иначе обязательный диалог блокирует приложение.
      if (mounted) setState(() => _isDownloading = false);
      if (result.type == ResultType.permissionDenied) {
        // "Install unknown apps" не разрешён для этого приложения —
        // системный APK-installer отказывает ещё до показа своего
        // диалога подтверждения. Разрешение per-app и не запрашивается
        // диалогом в рантайме (в отличие от camera/location) — единственный
        // путь юзера дать его — открыть системный экран настроек именно
        // для этого приложения-источника.
        await _openUnknownSourcesSettings();
        if (mounted) {
          setState(() => _error = AppStrings.updateAllowUnknownSources);
        }
      } else if (result.type != ResultType.done && mounted) {
        setState(() => _error = AppStrings.updateInstallerFailed);
      }
    } on DioException {
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _error = AppStrings.updateDownloadFailed;
        });
      }
    } catch (e) {
      debugPrint('Update install failed: $e');
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _error = AppStrings.updateInstallFailed;
        });
      }
    }
  }

  /// false — APK точно чужого пакета. null — проверить не удалось (канал не
  /// зарегистрирован, прошивка не разобрала APK): не запираем обязательный
  /// диалог, подпись всё равно сверит установщик Android.
  Future<bool?> _isOwnPackage(String path) async {
    try {
      return await _apkChannel.invokeMethod<bool>('isOwnPackage', path);
    } catch (_) {
      return null;
    }
  }

  Future<void> _openUnknownSourcesSettings() async {
    try {
      const packageName = "uz.geoagro.mobile";
      final intent = AndroidIntent(
        action: 'android.settings.MANAGE_UNKNOWN_APP_SOURCES',
        data: 'package:$packageName',
      );
      await intent.launch();
    } on PlatformException {
      // Некоторые OEM-прошивки (или Android < 8, где разрешение вообще
      // не per-app) не поддерживают этот action — открываем общий экран
      // настроек приложения как fallback, юзер сам найдёт нужный пункт.
      const packageName = "uz.geoagro.mobile";
      final intent = AndroidIntent(
        action: 'android.settings.APPLICATION_DETAILS_SETTINGS',
        data: 'package:$packageName',
      );
      await intent.launch();
    }
  }
}
