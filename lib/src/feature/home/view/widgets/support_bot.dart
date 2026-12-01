import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/localization/app_strings.dart';

const _botHandle = '@geoagro_bot';

/// Чат поддержки: приложение Telegram, без него — t.me в браузере. Не
/// открылось ничего — подсказка с «Nusxa oliş» хэндла. Общая для входа,
/// меню, профиля и экрана блокировки.
Future<void> openSupportBot(BuildContext context) async {
  for (final url in const [
    'tg://resolve?domain=geoagro_bot',
    'https://t.me/geoagro_bot',
  ]) {
    try {
      if (await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // Нет приложения под схему — пробуем следующую.
    }
  }
  if (!context.mounted) return;
  AppSnackBar.show(
    context,
    message: AppStrings.telegramOpenFailed,
    type: AppBannerType.warning,
    duration: const Duration(seconds: 8),
    actionLabel: "Nusxa oliş",
    onAction: () {
      Clipboard.setData(const ClipboardData(text: _botHandle));
      if (context.mounted) {
        AppSnackBar.success(context, message: "$_botHandle nusxalandi");
      }
    },
  );
}
