import 'package:agro_employee_public/src/feature/home/view/pages/natification_page.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../design_system/tokens/motion.dart';

import '../../feature/fermers/view/pages/farmer_plantations_page.dart';
import '../../feature/edit/view/page/edit_page.dart';
import '../../feature/edit/view/page/edit_remote_page.dart';
import '../setting/setup.dart';
import '../../feature/page/blocked_page.dart';
import '../../feature/home/view/pages/home_page.dart';
import '../../feature/home/view/pages/recheck_page.dart';
import '../../feature/home/view/pages/approved_page.dart';
import '../../feature/home/view/pages/plantation_view_page.dart';
import '../../feature/home/view/pages/pending_page.dart';
import '../../feature/auth/view/pages/login_page.dart';
import '../../feature/fermers/view/pages/fermers_page.dart';
import '../../feature/detail_page/view/pages/detail_page.dart';
import '../../data/model/plantation/new_plantation_model.dart';
import '../../feature/fermers/view/pages/fermer_create_page.dart';
import '../../feature/fermers/view/pages/fermer_edit_page.dart';
import '../../feature/google_map/view/pages/plantation_map_view_page.dart';
import '../../feature/nearby/view/pages/nearby_page.dart';
import '../../feature/google_map/sub_area_request.dart';
import '../../feature/google_map/view/pages/create_map_page.dart';
import '../../feature/google_map/contour_edit_request.dart';
import '../../feature/google_map/view/pages/contour_edit_page.dart';
import '../../feature/fermers/view/pages/farmers_statistics_page.dart';
import '../../feature/profile/view/pages/devices_page.dart';
import '../../feature/queue/view/pages/queue_screen.dart';
import '../../feature/tasks/view/pages/task_detail_page.dart';
import 'app_route_names.dart';
import '../../../dev/dev_menu_page.dart';

GlobalKey<NavigatorState> parentNavigatorKey = GlobalKey<NavigatorState>();

/// Карточка плантации раскрывается «зумом»: растёт из 0.92 и
/// проявляется; без анимаций — простой fade.
Page<dynamic> zoomTransitionPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<Object>(
    key: state.pageKey,
    transitionDuration: AppMotion.page,
    reverseTransitionDuration: AppMotion.pageReverse,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      if (MediaQuery.of(context).disableAnimations) {
        return FadeTransition(opacity: curved, child: child);
      }
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
    // Стёкла экрана размываются одним проходом (GlassSurface).
    child: BackdropGroup(child: child),
  );
}

/// Экран въезжает справа, уходящий сдвигается влево на треть;
/// без анимаций — fade.
Page<dynamic> customEachTransitionAnimation(
    BuildContext context, GoRouterState state, Widget child) {
  return CustomTransitionPage<Object>(
    key: state.pageKey,
    transitionDuration: AppMotion.page,
    reverseTransitionDuration: AppMotion.pageReverse,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      if (MediaQuery.of(context).disableAnimations) {
        return FadeTransition(opacity: curved, child: child);
      }
      final pushedAway = CurvedAnimation(
        parent: secondaryAnimation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween(begin: Offset.zero, end: const Offset(-0.3, 0))
            .animate(pushedAway),
        child: SlideTransition(
          position: Tween(begin: const Offset(1, 0), end: Offset.zero)
              .animate(curved),
          child: child,
        ),
      );
    },
    // Стёкла экрана размываются одним проходом (GlassSurface).
    child: BackdropGroup(child: child),
  );
}

@immutable
final class RouterConfigService {
  const RouterConfigService._();

  static final GoRouter blocRouter = GoRouter(
    navigatorKey: parentNavigatorKey,
    initialLocation: AppRouteNames.blocRoute,
    routes: [
      GoRoute(
        path: AppRouteNames.blocRoute,
        builder: (context, state) => const BlockedPage(),
      ),
    ],
  );

  /// Определяет начальный маршрут: нет токена → логин, иначе домой.
  static String get _initialLocation {
    if (accessToken == null) return AppRouteNames.login;
    return AppRouteNames.home;
  }

  static final GoRouter router = GoRouter(
    // debugLogDiagnostics: true,
    navigatorKey: parentNavigatorKey,
    initialLocation: _initialLocation,
    // MainActivity экспортирована: маршрут из intent (extra `route`) не
    // должен перебивать initialLocation, а без токена пускаем только на логин.
    overridePlatformDefaultLocation: true,
    redirect: (context, state) {
      final path = state.matchedLocation;
      if (accessToken != null || path == AppRouteNames.login) return null;
      if (kDebugMode && path == '/dev-menu') return null;
      return AppRouteNames.login;
    },
    routes: <RouteBase>[
      // Dev Menu: kDebugMode — константа, в release маршрут и DevMenuPage
      // вырезает tree-shaking.
      if (kDebugMode)
        GoRoute(
          path: '/dev-menu',
          builder: (context, state) => const DevMenuPage(),
        ),

      // Login
      GoRoute(
        path: AppRouteNames.login,
        pageBuilder: (context, state) =>
            customEachTransitionAnimation(context, state, const LoginPage()),
      ),

      // Home
      GoRoute(
        path: AppRouteNames.home,
        pageBuilder: (context, state) =>
            customEachTransitionAnimation(context, state, const HomePage()),
        routes: [
          // Approved Plantations Page
          GoRoute(
            path: AppRouteNames.approvedPage,
            pageBuilder: (context, state) => customEachTransitionAnimation(
              context,
              state,
              const ApprovedPage(),
            ),
          ),
          // Pending (Ko'rib chiqilmoqda) Plantations Page
          GoRoute(
            path: AppRouteNames.pendingPage,
            pageBuilder: (context, state) => customEachTransitionAnimation(
              context,
              state,
              const PendingPage(),
            ),
          ),
          GoRoute(
            path: AppRouteNames.plantationView,
            redirect: _requireIntExtra,
            pageBuilder: (context, state) => zoomTransitionPage(
              state,
              PlantationViewPage(id: state.extra as int),
            ),
          ),
          GoRoute(
            path: AppRouteNames.plantationMapView,
            redirect: (context, state) => state.extra is int ||
                    state.extra is (int, Map<String, dynamic>?)
                ? null
                : AppRouteNames.home,
            pageBuilder: (context, state) => customEachTransitionAnimation(
              context,
              state,
              // extra: id или (id, JSON детали) — с мини-карты.
              switch (state.extra) {
                (int id, Map<String, dynamic>? detail) =>
                  PlantationMapViewPage(plantationId: id, detailJson: detail),
                final extra =>
                  PlantationMapViewPage(plantationId: extra as int),
              },
            ),
          ),
          // Рисование участка внутри плантации (GA-32): возвращает точки.
          GoRoute(
            path: AppRouteNames.subAreaDraw,
            redirect: (context, state) =>
                state.extra is SubAreaRequest ? null : AppRouteNames.home,
            pageBuilder: (context, state) => customEachTransitionAnimation(
              context,
              state,
              CreateMapPage(subArea: state.extra as SubAreaRequest),
            ),
          ),
          GoRoute(
            path: AppRouteNames.contourEdit,
            redirect: (context, state) =>
                state.extra is ContourEditRequest ? null : AppRouteNames.home,
            pageBuilder: (context, state) => customEachTransitionAnimation(
              context,
              state,
              ContourEditPage(request: state.extra as ContourEditRequest),
            ),
          ),
          GoRoute(
            path: AppRouteNames.nearbyPlantations,
            pageBuilder: (context, state) => customEachTransitionAnimation(
              context,
              state,
              const NearbyPage(),
            ),
            routes: [
              // Форма плантации после контура и выбора фермера.
              GoRoute(
                path: AppRouteNames.detailPage,
                // Страница кастит farmerId и coordinates без проверки.
                redirect: (context, state) => switch (state.extra) {
                  <String, dynamic>{
                    'farmerId': int _,
                    'coordinates': List<Coordinate> _,
                  } =>
                    null,
                  _ => AppRouteNames.home,
                },
                pageBuilder: (context, state) => customEachTransitionAnimation(
                    context,
                    state,
                    DetailPage(model: state.extra as Map<String, dynamic>)),
              ),
            ],
          ),
          // Recheck (Rejected) Plantations Page
          GoRoute(
            path: AppRouteNames.recheckPage,
            pageBuilder: (context, state) => customEachTransitionAnimation(
              context,
              state,
              const RecheckPage(),
            ),
          ),
          // Natifications
          GoRoute(
            path: AppRouteNames.natificationPage,
            pageBuilder: (context, state) => customEachTransitionAnimation(
                context, state, NatificationPage()),
          ),

          // Farmer List Page
          GoRoute(
            path: AppRouteNames.farmers,
            pageBuilder: (context, state) => customEachTransitionAnimation(
                context,
                state,
                // extra == true — выбор фермера для нарисованного контура.
                FermersPage(pickMode: state.extra == true)),
            routes: [
              // Create Farmer page
              GoRoute(
                path: AppRouteNames.createFarmers,
                pageBuilder: (context, state) => customEachTransitionAnimation(
                    context, state, FermerCreatePage()),
              ),

              // Edit Farmer page
              GoRoute(
                path: AppRouteNames.editFarmer,
                redirect: _requireIntExtra,
                pageBuilder: (context, state) => customEachTransitionAnimation(
                    context,
                    state,
                    FermerEditPage(farmerId: state.extra as int)),
              ),

              // Farmer Plantations page
              GoRoute(
                path: AppRouteNames.farmerPlantations,
                pageBuilder: (context, state) {
                  final farmerId =
                      int.tryParse(state.uri.queryParameters['id'] ?? '0') ?? 0;
                  final farmerName =
                      state.uri.queryParameters['name'] ?? 'Fermer';
                  return customEachTransitionAnimation(
                    context,
                    state,
                    FarmerPlantationsPage(
                      farmerId:
                          farmerId, // Идёт в API: /api/mymap/plantations/?farmer_id=
                      farmerName: farmerName,
                    ),
                  );
                },
              ),

              // Farmers Statistics page
              GoRoute(
                path: AppRouteNames.farmersStatistics,
                pageBuilder: (context, state) => customEachTransitionAnimation(
                    context, state, const FarmersStatisticsPage()),
              ),

              // Connected devices page
              GoRoute(
                path: AppRouteNames.devices,
                pageBuilder: (context, state) => customEachTransitionAnimation(
                    context, state, const DevicesPage()),
              ),
            ],
          ),

          // Plantation Edit page
          GoRoute(
            path: AppRouteNames.editPage,
            redirect: _requireIntExtra,
            pageBuilder: (context, state) => customEachTransitionAnimation(
                context,
                state,
                EditPage(
                  id: state.extra as int,
                )),
          ),

          // Plantation Remote Edit page (без GPS, только административные поля)
          GoRoute(
            path: AppRouteNames.editRemotePage,
            redirect: _requireIntExtra,
            pageBuilder: (context, state) => customEachTransitionAnimation(
                context,
                state,
                EditRemotePage(
                  id: state.extra as int,
                )),
          ),

          // Task detail (список задач — вкладка на home)
          GoRoute(
            path: AppRouteNames.taskDetail,
            redirect: _requireIntExtra,
            pageBuilder: (context, state) => customEachTransitionAnimation(
              context,
              state,
              TaskDetailPage(taskId: state.extra as int),
            ),
          ),

          // Offline upload queue
          GoRoute(
            path: AppRouteNames.uploadQueue,
            pageBuilder: (context, state) => customEachTransitionAnimation(
                context, state, const QueueScreen()),
          ),
        ],
      ),
    ],
  );
}

/// extra теряется при восстановлении после смерти процесса и в диплинке —
/// без id экран не построить, уводим на главную.
String? _requireIntExtra(BuildContext context, GoRouterState state) =>
    state.extra is int ? null : AppRouteNames.home;
