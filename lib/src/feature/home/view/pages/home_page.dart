import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:home_widget/home_widget.dart';
import 'package:go_router/go_router.dart';

import '../../../../../localization/app_strings.dart';
import '../../../../core/routes/app_route_names.dart';
import '../../../../core/queue/upload_queue_provider.dart';
import '../../../../core/setting/interited_remote_notifair.dart';
import '../../../../core/version/version_check_service.dart';
import '../../../../data/repository/app_repository_impl.dart';
import '../../../../core/utils/check_before_open.dart';
import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../../../core/widgets/search_bar_widget.dart';
import '../../../../core/widgets/update_required_dialog.dart';
import '../../../fermers/view/pages/fermers_page.dart'
    show FermersPage, fermerPageVM;
import '../../../fermers/view/pages/farmers_statistics_page.dart'
    show FarmersStatisticsPage, farmersStatisticsVM;
import '../../../profile/view/pages/profile_settings_page.dart';
import '../../../tasks/view/pages/tasks_page.dart' show TasksPage, tasksVM;
import '../widgets/home_drower.dart';
import '../widgets/home_status_tabs.dart';
import 'approved_page.dart' show approvedPageVM;
import 'pending_page.dart' show pendingPageVM;
import 'recheck_page.dart' show rejectedPageVM;
import 'status_plantations_page.dart' show StatusPlantationsList;
import '../widgets/home_page_card_widget.dart';
import '../widgets/plantation_list_or_grid_widget.dart';
import '../../vm/home_page_vm.dart';
import '../pages/natification_page.dart' show notificationsVM;
import 'package:agro_employee_public/design_system/tokens/colors.dart'
    as design_colors;
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/utils/responsive.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/components/glass.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import '../../../../core/services/fcm_service.dart';
import '../../../../core/services/home_widget_service.dart';
import '../../../../core/setting/setup.dart' as app_setup;
import '../../../../core/storage/draft_store.dart';
import '../../../../data/model/plantation/new_plantation_model.dart';

final homePageVM = ChangeNotifierProvider.autoDispose<HomePageVm>((ref) {
  return HomePageVm(AppRepositoryImpl());
});

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  int _selectedIndex = 0;
  late ScrollController _scrollController;
  // Индексы вкладок, которые уже открывались хотя бы раз — их виджет
  // остаётся в IndexedStack (сохраняет scroll/состояние при возврате).
  // Не посещённые вкладки не строятся вообще, иначе IndexedStack
  // инстанцирует все 4 сразу при первом заходе на home и их initState()
  // тут же шлёт свои API-запросы (fermers/statistika/profile), хотя
  // видна только главная.
  final Set<int> _builtTabs = {0};
  // Меню вкладки «Uy» живёт во внутреннем Scaffold, а таб-бар — во внешнем
  // и рисуется поверх него: пока меню открыто, таб-бар уводим вниз.
  bool _drawerOpen = false;
  StreamSubscription<(String, Object?)>? _widgetLaunches;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    // Загружаем данные только для главной вкладки при первой загрузке
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadTabData(0); // Загружаем данные для главной вкладки
      // FCM init (и системный запрос разрешения на уведомления) — только
      // здесь, после успешного логина. Раньше это спрашивалось на
      // cold-start приложения, до входа вообще.
      FcmService().initialize();
      // Счётчик/список уведомлений обновляются при открытии главной и
      // страницы уведомлений (loadUnreadCount), без polling.
      _offerCreateDraft();
      _refreshHomeWidget();
      // Тап по виджету: и запуск приложения, и клики, пока оно открыто.
      _widgetLaunches = HomeWidget.launches(HomeWidgetService.routeFor)
          .listen((r) {
        // При обязательном обновлении экран лёг бы поверх диалога.
        if (!mounted || UpdateRequiredDialog.isOpen) return;
        // extra-int — только карточка плантации: её, как из списка,
        // открываем после проверки доступа.
        switch (r) {
          case (final path, final int id):
            pushIfLoaded<void>(context, path,
                () => AppRepositoryImpl().getPlantationDetail(id: id),
                extra: id);
          case (final path, final extra):
            context.push(path, extra: extra);
        }
      }, onError: (_) {});
    });
    // Ушли из приложения — на домашнем экране свежие числа.
    _lifecycle = AppLifecycleListener(onPause: _refreshHomeWidget);
  }

  void _refreshHomeWidget() => HomeWidgetService.refresh(
      queued: ref.read(uploadQueueServiceProvider).pendingCount);

  /// Пока открыта камера, Android может выгрузить приложение — после
  /// перезапуска юзер попадает сюда, а не в форму. Черновик формы
  /// сохраняется на paused, но открывался только при том же контуре,
  /// который заново не нарисовать. Возвращаем в форму с контуром из
  /// черновика; брошенная через «назад» форма черновик уже удалила.
  Future<void> _offerCreateDraft() async {
    final draft = await DraftStore.instance.readCreateDraft();
    if (draft == null || draft["user"] != app_setup.userId) return;
    final farmerId = draft["farmer_id"] as int?;
    final coords = (draft["coordinates"] as List<dynamic>? ?? [])
        .map((c) => Coordinate(
              latitude: (c["latitude"] as num).toDouble(),
              longitude: (c["longitude"] as num).toDouble(),
            ))
        .toList();
    if (farmerId == null || coords.length < 3 || !mounted) return;

    final resume = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Saqlanmagan plantatsiya"),
        content: const Text(
            "Oldingi safar töldirilgan ma'lumotlar saqlangan. Davom ettirasizmi?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(
                foregroundColor: context.colors.destructive),
            child: const Text("Öçiriş"),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text("Davom ettiriş"),
          ),
        ],
      ),
    );
    if (resume == null || !mounted) return;
    if (!resume) {
      await DraftStore.instance.clearCreateDraft();
      return;
    }
    context.push(
      "${AppRouteNames.home}${AppRouteNames.nearbyPlantations}/${AppRouteNames.detailPage}",
      extra: <String, dynamic>{
        "farmerId": farmerId,
        "coordinates": coords,
        "polygonArea": (draft["polygon_area"] as num?)?.toDouble(),
        "userLocation": draft["user_location"] as Map<String, dynamic>?,
        "collectedAt": draft["collected_at"] as String?,
      },
    );
  }

  Future<void> _checkAppVersion() async {
    if (!mounted) return;
    final remoteController = InheritedRemoteNotifier.maybeOf(context);
    final latestVersion = remoteController?.latestVersion;
    if (latestVersion == null || latestVersion.isEmpty) return;
    await VersionCheckService.checkVersionAndShowUpdateDialog(
      context,
      latestVersion,
      downloadUrl: remoteController?.apkDownloadUrl ?? '',
    );
  }

  /// Загрузить данные для конкретной вкладки
  void _loadTabData(int index) {
    switch (index) {
      case 0: // Главная страница
        final vm = ref.read(homePageVM);
        if (vm.plantationsList.isEmpty && !vm.isLoading) {
          vm.getPlantationsModel(isLoadMore: false);
        }
        ref.read(notificationsVM).loadUnreadCount();
        // Только счётчики — чтобы бейдж на вкладке задач был виден до того,
        // как пользователь туда зайдёт. Сам список грузится по заходу.
        ref.read(tasksVM).loadStats();
        break;
      case 1: // Задачи
        final tasksVm = ref.read(tasksVM);
        if (tasksVm.tasks.isEmpty && !tasksVm.isLoading) {
          tasksVm.load();
        }
        break;
      case 2: // Фермеры
        final fermerVm = ref.read(fermerPageVM);
        if (fermerVm.fermersList.isEmpty &&
            !fermerVm.isLoading &&
            !fermerVm.isFetchingMore) {
          fermerVm.getFermers(isLoadMore: false);
        }
        break;
      case 3: // Статистика
        final statsVm = ref.read(farmersStatisticsVM);
        if (statsVm.statistics == null && !statsVm.isLoading) {
          statsVm.initialize();
        }
        break;
      case 4: // Профиль
        // Профиль загружает данные при первом построении виджета
        break;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Remote Config часто догружается уже после открытия главной: maybeOf в
    // _checkAppVersion подписывает на RemoteController, и каждое его
    // обновление снова приходит сюда — проверяем версию ещё раз.
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkAppVersion());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _widgetLaunches?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  /// Не const: на вкладке задач висит бейдж с числом активных задач,
  /// он приходит из TasksVm.
  List<NavigationDestination> get _navDestinations {
    final activeTasks = ref.watch(tasksVM).activeCount;
    return [
      const NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: "Uy",
      ),
      NavigationDestination(
        icon: _CountBadge(
          count: activeTasks,
          color: design_colors.AppColors.error,
          child: const Icon(Icons.assignment_outlined),
        ),
        selectedIcon: _CountBadge(
          count: activeTasks,
          color: design_colors.AppColors.error,
          child: const Icon(Icons.assignment),
        ),
        label: AppStrings.tasks,
      ),
      const NavigationDestination(
        icon: Icon(Icons.agriculture_outlined),
        selectedIcon: Icon(Icons.agriculture),
        label: "Fermerlar",
      ),
      const NavigationDestination(
        icon: Icon(Icons.bar_chart_outlined),
        selectedIcon: Icon(Icons.bar_chart),
        label: "Statistika",
      ),
      const NavigationDestination(
        icon: Icon(Icons.person_outline),
        selectedIcon: Icon(Icons.person),
        label: "Profil",
      ),
    ];
  }

  void _onNavSelect(int index) {
    setState(() {
      _selectedIndex = index;
      _builtTabs.add(index);
    });
    _loadTabData(index);
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(homePageVM);

    // Скрытые вкладки — с выключенным TickerMode: не крутят анимации и не
    // показывают тосты ошибок загрузки (LoadErrorBanner ждёт их показа).
    final tabs = [
      for (final (i, tab) in <Widget>[
        _buildContent(vm),
        _builtTabs.contains(1) ? const TasksPage() : const SizedBox.shrink(),
        _builtTabs.contains(2) ? const FermersPage() : const SizedBox.shrink(),
        _builtTabs.contains(3)
            ? const FarmersStatisticsPage()
            : const SizedBox.shrink(),
        _builtTabs.contains(4)
            ? const ProfileSettingsPage()
            : const SizedBox.shrink(),
      ].indexed)
        TickerMode(enabled: i == _selectedIndex, child: tab),
    ];

    final navDestinations = _navDestinations;
    final showSidebar = Responsive.shouldShowSidebar(context);

    if (showSidebar) {
      return Scaffold(
        backgroundColor: context.colors.background,
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _onNavSelect,
              labelType: NavigationRailLabelType.all,
              backgroundColor: context.colors.surfaceVariant,
              selectedIconTheme: IconThemeData(color: context.colors.accent),
              selectedLabelTextStyle: AppTypography.labelSmall(context)
                  .copyWith(color: context.colors.accent),
              unselectedLabelTextStyle: AppTypography.labelSmall(context)
                  .copyWith(color: context.colors.textSecondary),
              destinations: navDestinations
                  .map((d) => NavigationRailDestination(
                        icon: d.icon,
                        selectedIcon: d.selectedIcon,
                        label: Text(d.label),
                      ))
                  .toList(),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: IndexedStack(
                index: _selectedIndex,
                children: tabs,
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: context.colors.background,
      // Контент уходит под стеклянную панель; нижний отступ списков
      // Scaffold добавляет в MediaQuery.padding сам.
      extendBody: true,
      body: IndexedStack(
        index: _selectedIndex,
        children: tabs,
      ),
      bottomNavigationBar: IgnorePointer(
        ignoring: _drawerOpen,
        child: ExcludeSemantics(
          excluding: _drawerOpen,
          child: AnimatedSlide(
            offset: _drawerOpen ? const Offset(0, 1) : Offset.zero,
            duration: AppMotion.of(context, AppMotion.normal),
            curve: AppMotion.easeOut,
            child: GlassTabBar(
              destinations: navDestinations,
              selectedIndex: _selectedIndex,
              onSelected: _onNavSelect,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(HomePageVm vm) {
    final c = context.colors;
    // Один Scaffold на все состояния: поиск и кнопки не пересоздаются,
    // а тело плавно переходит skeleton → список.
    // Builder — под внешним Scaffold: его MediaQuery знает высоту таб-бара.
    return Builder(builder: (inner) {
      final tabBarInset = MediaQuery.paddingOf(inner).bottom;
      return Scaffold(
        backgroundColor: c.background,
        appBar: CustomAppBarWidget(
          title: "Uy",
          canPop: false,
          actions: [
            const _QueueBadgeButton(),
            Consumer(
              builder: (context, ref, child) {
                final unreadCount = ref.watch(notificationsVM).unreadCount;
                return IconButton(
                  tooltip: "Bildirişnomalar",
                  color: c.accent,
                  onPressed: () => context.push(
                      "${AppRouteNames.home}${AppRouteNames.natificationPage}"),
                  icon: _CountBadge(
                    count: unreadCount,
                    color: design_colors.AppColors.error,
                    child: const Icon(Icons.notifications_none_rounded),
                  ),
                );
              },
            ),
            const SizedBox(width: 4),
          ],
        ),
        // Кнопка внизу справа, где в 4.2.x был «+»: открывает карту
        // плантаций, добавление — оттуда («+» на карте). Над таб-баром —
        // Scaffold ставит FAB с учётом только клавиатуры, таб-бар
        // (extendBody внешнего Scaffold) обходим сами.
        floatingActionButton: Padding(
          padding: EdgeInsets.only(bottom: tabBarInset),
          child: FloatingActionButton(
            heroTag: 'homeFab',
            tooltip: AppStrings.nearbyTitle,
            onPressed: () => context.push(
                "${AppRouteNames.home}${AppRouteNames.nearbyPlantations}"),
            child: const Icon(Icons.map_rounded, size: 28),
          ),
        ),
        // MediaQuery этого State — до внешнего Scaffold: в нём нет нижнего
        // отступа под таб-бар (extendBody), который меню и не нужен.
        drawer: MediaQuery(
          data: MediaQuery.of(context),
          child: const HomeDrawer(),
        ),
        onDrawerChanged: (open) => setState(() => _drawerOpen = open),
        // Свайп влево-вправо — списки по статусу. Меню из-под левого
        // края открывается по-прежнему: его зона — узкая полоса у края.
        body: HomeStatusTabs(tabs: [
          (
            "Hammasi",
            Column(
              children: [
                SearchBarWidget(onSearchChanged: vm.search),
                Expanded(
                  child: PlantationListStates(
                    isLoading: vm.isLoading,
                    errorMessage: vm.errorMessage,
                    errors: vm,
                    onRefresh: () async {
                      await vm.getPlantationsModel();
                      final error = vm.refreshError;
                      if (error != null && mounted) {
                        AppSnackBar.error(context, message: error);
                      }
                    },
                    emptyMessage: vm.searchQuery != null
                        ? searchEmptyMessage
                        : "Hududingizda hali boğ, issiqxona yoki uzumzor yöq",
                    items: vm.plantationsList,
                    controller: _scrollController,
                    canLoadNext: vm.canLoadNext,
                    isFetchingMore: vm.isFetchingMore,
                    onLoadMore: () => vm.getPlantationsModel(isLoadMore: true),
                    itemBuilder: (plantation) => HomePageCardWidget(
                      plantation: plantation,
                      showEditButton: true,
                      onChanged: () => vm.getPlantationsModel(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          (
            // «Körib çiqilmoqda» в четверти полосы ужимается мельче соседей.
            "Tekşiruvda",
            StatusPlantationsList(
              emptyMessage: "Körib çiqilayotgan plantatsiyalar yöq",
              provider: pendingPageVM,
            ),
          ),
          (
            AppStrings.approved,
            StatusPlantationsList(
              emptyMessage: "Tasdiqlangan plantatsiyalar yöq",
              provider: approvedPageVM,
            ),
          ),
          (
            AppStrings.rejected,
            StatusPlantationsList(
              emptyMessage: "Rad etilgan plantatsiyalar yöq",
              provider: rejectedPageVM,
            ),
          ),
        ]),
      );
    });
  }
}

/// Бейдж-счётчик на иконке: белый текст 12 dp на заливке ≥4.5:1.
class _CountBadge extends StatelessWidget {
  final int count;
  final Color color;
  final Widget child;
  const _CountBadge(
      {required this.count, required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    return Badge(
      isLabelVisible: count > 0,
      backgroundColor: color,
      textColor: Colors.white,
      largeSize: 18,
      textStyle: AppTypography.labelSmall(context),
      label: Text(count > 99 ? '99+' : '$count'),
      child: child,
    );
  }
}

/// Значок офлайн-очереди с бейджем — читает только локальный
/// UploadQueueService (диск/память), никаких сетевых запросов, поэтому
/// работает и виден даже когда сети нет и HomePage застряла на
/// error/loading экране.
class _QueueBadgeButton extends ConsumerWidget {
  const _QueueBadgeButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingCount = ref.watch(uploadQueueServiceProvider).pendingCount;
    return IconButton(
      tooltip: "Yuboriş navbati",
      color: context.colors.accent,
      onPressed: () =>
          context.push("${AppRouteNames.home}${AppRouteNames.uploadQueue}"),
      icon: _CountBadge(
        count: pendingCount,
        color: design_colors.AppColors.warning,
        child: const Icon(Icons.cloud_upload_outlined),
      ),
    );
  }
}
