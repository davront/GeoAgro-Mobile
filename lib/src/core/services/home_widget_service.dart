import 'dart:convert';
import 'dart:developer';

import 'package:home_widget/home_widget.dart';

import '../../../localization/app_strings.dart';
import '../../data/model/plantation/plantations_list_model.dart';
import '../routes/app_route_names.dart';
import '../server/api/api.dart';
import '../server/api/api_constants.dart';
import '../setting/setup.dart';

/// Виджет на домашнем экране (android: GeoAgroWidget.kt): мои плантации по
/// статусам и последние отклонённые. Сам виджет в сеть не ходит — данные
/// кладёт приложение, пока открыто: при заходе на главную и уходе в фон.
// ponytail: без фонового обновления — виджет показывает время последней
// загрузки; нужен свежий без открытия приложения → workmanager.
abstract final class HomeWidgetService {
  static const _provider = 'uz.geoagro.mobile.GeoAgroWidget';

  /// Растёт при каждом clear(): ответ refresh, начатого до выхода, отбрасывается.
  static int _session = 0;

  /// Сеть недоступна — старые числа остаются, обновляется только очередь.
  static Future<void> refresh({required int queued}) async {
    try {
      if (accessToken == null) return await clear();
      final session = _session;
      await HomeWidget.saveWidgetData('queued', queued);
      final pages = await Future.wait(
          ['rejected', 'pending', 'approved'].map(_firstPage));
      // Пока шли запросы, вышли из аккаунта (clear() сменил сессию): не
      // возвращаем в виджет плантации прошлого пользователя.
      if (session != _session) return;
      if (pages.every((p) => p != null)) {
        final [rejected!, pending!, approved!] = pages;
        await HomeWidget.saveWidgetData('signed_in', true);
        await HomeWidget.saveWidgetData('rejected', rejected.count ?? 0);
        await HomeWidget.saveWidgetData('pending', pending.count ?? 0);
        await HomeWidget.saveWidgetData('approved', approved.count ?? 0);
        await HomeWidget.saveWidgetData(
            'rows', jsonEncode(rejectedRows(rejected.results ?? [])));
        // Время, а не готовая строка: виджет сам пишет «keça»/дату,
        // когда данные устарели (GeoAgroWidget.updatedLabel).
        await HomeWidget.saveWidgetData(
            'updated_at', DateTime.now().millisecondsSinceEpoch);
      }
      await HomeWidget.updateWidget(qualifiedAndroidName: _provider);
    } catch (e) {
      log('HomeWidgetService.refresh: $e');
    }
  }

  /// После выхода на домашнем экране не остаётся чужих плантаций.
  static Future<void> clear() async {
    _session++;
    try {
      for (final key in ['rejected', 'pending', 'approved', 'rows', 'updated_at']) {
        await HomeWidget.saveWidgetData(key, null);
      }
      await HomeWidget.saveWidgetData('queued', 0);
      await HomeWidget.saveWidgetData('signed_in', false);
      await HomeWidget.updateWidget(qualifiedAndroidName: _provider);
    } catch (e) {
      log('HomeWidgetService.clear: $e');
    }
  }

  static Future<PlantationsListModel?> _firstPage(String status) async {
    final data = await ApiService.get(ApiConst.apiPlantations,
        ApiParams.plantationsListParams(status: status, page: 1));
    return data == null ? null : PlantationsListModel.fromJson(jsonDecode(data));
  }

  /// Три строки «Tuzatiş kerak» для большого виджета.
  static List<Map<String, Object?>> rejectedRows(List<Result> list) => [
        for (final p in list.where((p) => p.id != null).take(3))
          {
            'id': p.id,
            'title': AppStrings.plantationTitle(p.id),
            'meta': [p.farmerName, p.district?.name]
                .whereType<String>()
                .where((s) => s.isNotEmpty)
                .join(' · '),
          }
      ];

  /// Куда ведёт тап по виджету: (путь, extra). Только известные экраны —
  /// MainActivity экспортирована, такой Uri может прислать любое приложение.
  /// null — просто открыть приложение.
  static (String, Object?)? routeFor(Uri uri) {
    if (uri.scheme != 'geoagro' || uri.host != 'widget') return null;
    const home = AppRouteNames.home;
    return switch (uri.path) {
      '/rejected' => ('$home${AppRouteNames.recheckPage}', null),
      '/pending' => ('$home${AppRouteNames.pendingPage}', null),
      '/approved' => ('$home${AppRouteNames.approvedPage}', null),
      '/map' => ('$home${AppRouteNames.nearbyPlantations}', null),
      '/plantation' => switch (int.tryParse(uri.queryParameters['id'] ?? '')) {
          final id? when id > 0 => ('$home${AppRouteNames.plantationView}', id),
          _ => null,
        },
      _ => null,
    };
  }
}
