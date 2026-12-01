import "package:flutter_riverpod/flutter_riverpod.dart";
import 'package:flutter_riverpod/legacy.dart';

import "../routes/router_config.dart";
import "package:flutter/material.dart";
import "package:flutter_localizations/flutter_localizations.dart";

import "../setting/remote_controller.dart";
import "../setting/interited_remote_notifair.dart";
import '../../../design_system/theme/theme_provider.dart';
import '../../../localization/uz_material_localizations.dart';

// Provider for theme
final themeProvider = ChangeNotifierProvider<AppThemeProvider>((ref) {
  return AppThemeProvider();
});

class AppMaterialContext extends ConsumerWidget {
  final RemoteController remoteController;

  const AppMaterialContext({super.key, required this.remoteController});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeNotifier = ref.watch(themeProvider);

    return InheritedRemoteNotifier(
      remoteController: remoteController,
      child: Builder(
        builder: (context) {
          final isBlocked = InheritedRemoteNotifier.of(context).isBlocked;

          return MaterialApp.router(
            debugShowCheckedModeBanner: false,
            routerConfig: isBlocked
                ? RouterConfigService.blocRouter
                : RouterConfigService.router,
            theme: themeNotifier.getTheme(Brightness.light),
            darkTheme: themeNotifier.getTheme(Brightness.dark),
            themeMode: themeNotifier.themeMode,
            // Тема перетекает целиком (Material и context.colors). MediaQuery
            // здесь от View (fromView): подписка обновится при смене флага.
            themeAnimationDuration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            themeAnimationCurve: Curves.easeOutCubic,
            locale: const Locale('uz'),
            supportedLocales: const [Locale('uz'), Locale('ru'), Locale('en')],
            // Первым — наш uz: Material на новом алфавите, как AppStrings.
            localizationsDelegates: const [
              UzMaterialLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            // Крупный системный шрифт не ломает вёрстку: максимум 1.3.
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: child!,
            ),
          );
        },
      ),
    );
  }
}
