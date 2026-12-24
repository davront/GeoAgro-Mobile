import 'package:flutter/widgets.dart';

import 'package:agro_employee_public/design_system/components/banners.dart';

/// Номер неудачной загрузки списка у VM: каждая неудача — `errorSeq++`.
/// [LoadErrorBanner] показывает тост один раз на номер и запоминает
/// показанный здесь же, в VM: так тост будет и у двух неудач подряд с одним
/// текстом, и у неудачи до показа экрана, но не у старой при повторном
/// открытии экрана (VM переживает экран).
mixin LoadErrorSeq {
  int errorSeq = 0;
  int toastedErrorSeq = 0;
}

/// Ошибка загрузки списка — тостом, а не экраном ошибки: экран остаётся
/// (старые данные или пустое состояние с pull-to-refresh).
/// Скрытая копия экрана (вкладка под открытым маршрутом, неактивная
/// вкладка — TickerMode выключен) и [active] == false молчат и номер не
/// тратят: тост покажет видимая копия или этот экран, когда станет активным.
/// [error] == null при новом номере — номер просто тратится (ошибку уже
/// показал экран сам, например тостом обновления).
class LoadErrorBanner extends StatelessWidget {
  final LoadErrorSeq source;
  final String? error;
  final bool active;
  final Widget child;

  const LoadErrorBanner({
    super.key,
    required this.source,
    required this.error,
    this.active = true,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    // Вызов всегда — подписка: экран снова станет видимым → перестроится.
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && active && source.errorSeq != source.toastedErrorSeq) {
      source.toastedErrorSeq = source.errorSeq;
      final error = this.error;
      if (error != null) {
        // Не во время build: ScaffoldMessenger перестраивается сам.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          AppSnackBar.show(context, message: error, type: AppBannerType.error);
        });
      }
    }
    return child;
  }
}
