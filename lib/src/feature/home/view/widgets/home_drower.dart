import 'dart:async';
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/core/queue/upload_queue_provider.dart';
import 'package:agro_employee_public/src/core/routes/app_route_names.dart';
import 'package:agro_employee_public/src/core/services/analytics_service.dart';
import 'package:agro_employee_public/src/core/services/fcm_service.dart';
import 'package:agro_employee_public/src/core/setting/setup.dart';
import 'package:agro_employee_public/src/core/storage/app_storage.dart';
import 'package:agro_employee_public/src/core/version/version_check_service.dart';
import 'package:agro_employee_public/src/data/model/user/user_info_model.dart';
import 'package:agro_employee_public/src/data/repository/app_repository_impl.dart';
import 'package:agro_employee_public/src/feature/fermers/view/pages/fermers_page.dart'
    show fermerPageVM;
import 'package:agro_employee_public/src/feature/home/view/pages/home_page.dart'
    show homePageVM;
import 'package:agro_employee_public/src/feature/home/view/pages/natification_page.dart'
    show notificationsVM;
import 'package:agro_employee_public/src/feature/tasks/view/pages/tasks_page.dart'
    show tasksVM;
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'home_ui.dart';
import 'support_bot.dart';
import 'package:agro_employee_public/src/core/tools/uzbek_phone_formatter.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

class HomeDrawer extends ConsumerStatefulWidget {
  const HomeDrawer({super.key});

  @override
  ConsumerState<HomeDrawer> createState() => _HomeDrawerState();
}

class _HomeDrawerState extends ConsumerState<HomeDrawer> {
  UserInfoModel? userInfo;
  bool isLoading = true;
  String? currentAppVersion;
  final AppRepositoryImpl _appRepositoryImpl = AppRepositoryImpl();

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
    _loadCurrentVersion();
  }

  Future<void> _loadCurrentVersion() async {
    final version = await VersionCheckService.getCurrentVersionForDisplay();
    if (!mounted) return;
    setState(() {
      currentAppVersion = version;
    });
  }

  Future<void> _loadUserInfo() async {
    try {
      final data = await _appRepositoryImpl.getUserInfo();
      // Виджет (drawer) может быть закрыт/unmounted, пока await ещё
      // в полёте — setState() на unmounted State кидает null check
      // на внутреннем _element, необрабатываемо снаружи.
      if (!mounted) return;
      if (data != null) {
        final jsonData = jsonDecode(data);
        setState(() {
          userInfo = UserInfoModel.fromJson(jsonData);
          isLoading = false;
        });
        // Проверка версии теперь в HomePage.initState() — срабатывает
        // сразу на главном экране, не только при открытии этой панели.
      } else {
        setState(() {
          isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Сначала закрываем панель, иначе после «назад» она снова открыта.
    VoidCallback open(String path) => () {
          Navigator.of(context).pop();
          context.push(path);
        };
    final items = <(IconData, String, VoidCallback)>[
      (
        Icons.travel_explore_rounded,
        AppStrings.nearbyTitle,
        open("${AppRouteNames.home}${AppRouteNames.nearbyPlantations}"),
      ),
      (
        Icons.highlight_off_rounded,
        "Rad etilgan",
        open("${AppRouteNames.home}${AppRouteNames.recheckPage}"),
      ),
      (
        Icons.timelapse_rounded,
        "Körib çiqilmoqda",
        open("${AppRouteNames.home}${AppRouteNames.pendingPage}"),
      ),
      (
        Icons.verified_outlined,
        "Tasdiqlangan",
        open("${AppRouteNames.home}${AppRouteNames.approvedPage}"),
      ),
      (
        Icons.analytics_outlined,
        "Fermerlar statistikasi",
        open(
            "${AppRouteNames.home}${AppRouteNames.farmers}/${AppRouteNames.farmersStatistics}"),
      ),
      (
        Icons.support_agent_rounded,
        "Qöllab-quvvatlaş",
        () => openSupportBot(context),
      ),
    ];
    return Drawer(
      backgroundColor: context.colors.background,
      // Чёрное меню на чёрной странице: скрим не виден, край держит линия.
      shape: context.colors.isDark
          ? Border(right: BorderSide(color: context.colors.divider))
          : null,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.md, AppSpacing.lg, AppSpacing.md, AppSpacing.md),
          children: [
            _ModernDrawerHeader(userInfo: userInfo, isLoading: isLoading),
            const SizedBox(height: AppSpacing.lg),
            for (var i = 0; i < items.length; i++)
              GroupedTile(
                first: i == 0,
                last: i == items.length - 1,
                dividerIndent: 54,
                onTap: items[i].$3,
                child: _DrawerRow(icon: items[i].$1, label: items[i].$2),
              ),
            const SizedBox(height: AppSpacing.lg),
            GroupedTile(
              first: true,
              last: true,
              onTap: () => confirmAndLogout(context),
              child: _DrawerRow(
                icon: Icons.logout_rounded,
                label: "Çiqiş",
                color: context.colors.destructive,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (currentAppVersion != null)
              Text(
                'GeoAgro v$currentAppVersion',
                textAlign: TextAlign.center,
                style: AppTypography.caption(context).copyWith(
                  color: context.colors.textTertiary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

bool _loggingOut = false;

/// Выход из бокового меню и из профиля: подтверждение, снятие push-токена,
/// очистка очереди, хранилища (вместе с черновиками) и кэша, переход на логин.
/// Контейнер и роутер берём до await: экран могут закрыть, пока идёт сеть,
/// а сбросить кэш и уйти на логин нужно в любом случае.
Future<void> confirmAndLogout(BuildContext context) async {
  if (_loggingOut) return;
  final container = ProviderScope.containerOf(context, listen: false);
  final router = GoRouter.of(context);
  final overlay = Overlay.of(context, rootOverlay: true);
  final queue = container.read(uploadQueueServiceProvider);
  final pending = queue.pendingCount;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text(AppStrings.logoutTitle),
      content: Text(pending > 0
          ? AppStrings.logoutQueueWarning(pending)
          : AppStrings.logoutMessage),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text(AppStrings.buttonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(
              foregroundColor: dialogContext.colors.destructive),
          child: const Text(AppStrings.logout),
        ),
      ],
    ),
  );
  if (confirmed != true || _loggingOut) return;
  // Пока снимаем токен (до ~4 с), повторное «Çiqiş» игнорируем, а
  // пользователь видит, что выход идёт.
  _loggingOut = true;
  final progress = OverlayEntry(builder: (_) => const _LogoutProgress());
  overlay.insert(progress);
  try {
    // Push-токен снимаем с бэкенда, пока access-токен ещё жив. deleteToken
    // сам ждёт не дольше ~4 с; catch — если Firebase не инициализирован.
    try {
      await FcmService().deleteToken();
    } catch (_) {}
    // Очередь не привязана к аккаунту: после входа другого пользователя
    // чужие записи ушли бы от его имени. Пользователь предупреждён выше.
    // Сбой одного шага (напр. FileSystemException в каталоге очереди) не
    // должен оставить пользователя залогиненным — идём дальше.
    for (final step in [
      queue.clearAll,
      AppStorage.clearAllData,
      AnalyticsService.clearUser,
    ]) {
      try {
        await step();
      } catch (_) {}
    }
    accessToken = null;
    userId = 0;
    districtId = 0;
    username = null;
    invalidateUserProviders(container);
    router.go(AppRouteNames.login);
  } finally {
    progress.remove();
    _loggingOut = false;
  }
}

/// Плашка «Çiqilmoqda…» поверх экрана на время выхода. Касания глотает:
/// иначе за эти секунды можно начать запись, которую clearAll тут же сотрёт.
/// BlockSemantics — то же для TalkBack: его двойной тап идёт мимо hit-test.
class _LogoutProgress extends StatelessWidget {
  const _LogoutProgress();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlockSemantics(
        child: Stack(
      children: [
        const ModalBarrier(dismissible: false),
        Center(
          child: Semantics(
            liveRegion: true,
            child: Material(
              color: c.surfaceElevated,
              elevation: 6,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: c.accent),
                    ),
                    const SizedBox(width: 12),
                    Text(AppStrings.loggingOut,
                        style: AppTypography.body(context)
                            .copyWith(color: c.textPrimary)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ));
  }
}

/// Инициалы для аватара — одни в меню и профиле: две буквы (имя и
/// фамилия или первые две одного слова), без имени — «GA».
String userInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty);
  if (parts.isEmpty) return "GA";
  final initials = parts.length == 1
      ? parts.first.characters.take(2).toString()
      : '${parts.first.characters.first}${parts.last.characters.first}';
  return initials.toUpperCase();
}

/// Сбрасывает кэш данных пользователя (фермеры, задачи, уведомления),
/// иначе следующий вошедший увидит чужие данные. Общая для ручного выхода
/// и форс-логаута в TokenInterceptor.
void invalidateUserProviders(ProviderContainer container) {
  container.invalidate(homePageVM);
  container.invalidate(fermerPageVM);
  container.invalidate(notificationsVM);
  container.invalidate(tasksVM);
  clearUserImageCache();
}

/// Фото плантаций прошлого пользователя — в кэше картинок (диск и память).
/// Best-effort: сбой очистки не должен мешать выходу. Отдельно — для
/// форс-логаута без контекста, где провайдеры сбросить нечем.
void clearUserImageCache() {
  unawaited(CachedNetworkImageProvider.defaultCacheManager
      .emptyCache()
      .catchError((Object _) {}));
  PaintingBinding.instance.imageCache.clear();
}

class _ModernDrawerHeader extends StatelessWidget {
  final UserInfoModel? userInfo;
  final bool isLoading;

  const _ModernDrawerHeader({
    required this.userInfo,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final secondary =
        AppTypography.bodySmall(context).copyWith(color: c.textSecondary);
    return Row(
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: c.accent.withValues(alpha: 0.15),
          child: Text(
            userInitials(userInfo?.displayName ?? ""),
            style: AppTypography.title(context).copyWith(color: c.accent),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isLoading
                    ? "Maʼlumotlar yuklanmoqda…"
                    : (userInfo?.displayName.isNotEmpty == true
                        ? userInfo!.displayName
                        : "Foydalanuvçi"),
                style: AppTypography.title(context).copyWith(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if ((userInfo?.districtName ?? "").isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(userInfo!.districtName, style: secondary),
              ],
              if ((userInfo?.phoneNumber ?? "").isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  UzbekPhoneFormatter.display(userInfo!.phoneNumber),
                  style: secondary.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Строка grouped-блока меню: иконка, подпись, шеврон.
class _DrawerRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const _DrawerRow({required this.icon, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.ms),
        child: Row(
          children: [
            Icon(icon, size: 22, color: color ?? c.textTertiary),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                style: AppTypography.body(context).copyWith(
                  color: color ?? c.textPrimary,
                ),
              ),
            ),
            if (color == null)
              Icon(Icons.chevron_right_rounded,
                  size: 22, color: c.textTertiary),
          ],
        ),
      ),
    );
  }
}
