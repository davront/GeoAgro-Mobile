import 'dart:math' as math;

import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/routes/app_route_names.dart';
import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../map_colors.dart';
import '../../map_geometry.dart';
import '../../sub_area_request.dart';
import '../../vm/create_map_page_vm.dart';
import '../widgets/create_map_page_button_widgets.dart';
import '../widgets/center_ruler_widget.dart';
import '../../../../data/model/plantation/forme_map_model.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/components/glass.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';

final mapPageVM = ChangeNotifierProvider.autoDispose<CreateMapPageVm>((ref) {
  return CreateMapPageVm();
});

/// Своя модель для участка: экран контура в создании остаётся открытым
/// под формой, и общий провайдер затёр бы его точки и контроллер карты.
final subAreaMapVM = ChangeNotifierProvider.autoDispose<CreateMapPageVm>((ref) {
  return CreateMapPageVm();
});

/// Режим рисования новой плантации на странице «Yaqin plantatsiyalar»:
/// своей страницы и маршрута нет. Фермера выбирают после контура.
class CreateMapPage extends ConsumerStatefulWidget {
  /// Выход из режима рисования обратно к просмотру карты.
  final VoidCallback? onClose;

  /// Режим участка внутри плантации (GA-32), открыт маршрутом
  /// `/subAreaDraw`; «Tayyor» возвращает точки через pop.
  final SubAreaRequest? subArea;

  const CreateMapPage({super.key, this.onClose, this.subArea})
      : assert((onClose == null) != (subArea == null));

  static ChangeNotifierProvider<CreateMapPageVm> vmProvider(
          SubAreaRequest? subArea) =>
      subArea == null ? mapPageVM : subAreaMapVM;

  @override
  ConsumerState<CreateMapPage> createState() => _CreateMapPageState();
}

class _CreateMapPageState extends ConsumerState<CreateMapPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _vm = CreateMapPage.vmProvider(widget.subArea);

  // Тряска нижней панели при ошибке валидации (≈6 dp, 3 цикла).
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: AppMotion.page,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final sub = widget.subArea;
    // До onMapCreated: карта открывается сразу на плантации.
    if (sub != null) ref.read(_vm).configureSubArea(sub);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || sub != null) return;
      final vm = ref.read(_vm);
      vm.getCurrentLocation();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shake.dispose();
    super.dispose();
  }

  // Вернулись из настроек или системного диалога — пробуем GPS снова.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || widget.subArea != null) return;
    final vm = ref.read(_vm);
    // При denied recheck снова открыл бы системный диалог (он сам даёт
    // resumed) — запрос только по кнопке «Ruxsat berish».
    if (vm.locationProblem == LocationProblem.denied) return;
    if (vm.locationProblem != null || vm.currentLocation == null) {
      vm.recheckLocation();
    }
  }

  void _showError(String message) {
    HapticFeedback.heavyImpact();
    if (!MediaQuery.of(context).disableAnimations) _shake.forward(from: 0);
    AppSnackBar.error(context, message: message);
  }

  // Второй тап «Keyingi» во время перехода открыл бы форму дважды.
  bool _navigating = false;

  Future<void> _onNext(CreateMapPageVm vm) async {
    if (_navigating) return;
    if (vm.drawingPoints.length < 3) {
      _showError("Kamida 3 ta nuqta qöying");
      return;
    }
    // Валидация координат с учетом limit_km (включает проверку currentLocation)
    final validationError =
        vm.validateCoordinatesWithLimit(vm.drawingPoints, vm.currentLocation);
    if (validationError != null) {
      _showError(validationError);
      return;
    }
    if (vm.hasSelfIntersection()) {
      _showError("Çegara öz-özini kesib ötmoqda");
      return;
    }
    // Свежие соседи вокруг контура — все плантации, не только свой район.
    _navigating = true;
    final bool nearbyChecked;
    try {
      nearbyChecked = await vm.loadNearbyAroundDrawing();
    } finally {
      _navigating = false;
    }
    if (!mounted) return;
    // Без проверки соседей контур не пропускаем: нарисовать поверх чужой
    // плантации нельзя ни онлайн, ни офлайн.
    if (!nearbyChecked) {
      _showError(
          "Qöşni plantatsiyalar yuklanmadi, kesişiş tekşirilmadi. Internetni tekşirib, qayta urinib köring");
      return;
    }
    if (vm.checkPolygonOverlap()) {
      _showError(
          "Plantatsiya boşqa plantatsiyalar ustiga çizilgan. Iltimos, boşqa joy tanlang");
      return;
    }

    final value = vm.cordinatesConverter();

    // GPS-точка юзера. Без реального фикса валидация выше не пропустит.
    final currentLocation = vm.currentLocation!;
    final userLocationMap = {
      "latitude": currentLocation.latitude,
      "longitude": currentLocation.longitude,
    };

    // Фермер — после контура: рисуют на месте, документы потом.
    _navigating = true;
    final int? farmerId;
    try {
      farmerId = await context.push<int>(
        "${AppRouteNames.home}${AppRouteNames.farmers}",
        extra: true,
      );
    } finally {
      _navigating = false;
    }
    if (farmerId == null || !mounted) return;

    final model = {
      "farmerId": farmerId,
      "coordinates": value,
      // Копия: правка контура после «назад» не меняет уже открытую форму.
      "latLon": List<LatLng>.of(vm.drawingPoints),
      "polygonArea": vm.getPolygonArea(),
      // Передаем текущее местоположение пользователя для user_location
      "userLocation": userLocationMap,
      // Момент реальной GPS-фиксации/antifraud-проверки —
      // не момент финального сабмита формы (тот может
      // случиться намного позже, особенно офлайн).
      "collectedAt": DateTime.now().toIso8601String(),
    };
    _navigating = true;
    try {
      await context.push(
        "${AppRouteNames.home}${AppRouteNames.nearbyPlantations}/${AppRouteNames.detailPage}",
        extra: model,
      );
    } finally {
      _navigating = false;
    }
  }

  void _exit() {
    final onClose = widget.onClose;
    onClose != null ? onClose() : context.pop();
  }

  /// Участок: те же проверки, что делает бэк; точки — в форму.
  void _onDone(CreateMapPageVm vm) {
    final sub = widget.subArea!;
    final error = validateSubArea(
      area: vm.drawingPoints,
      contour: sub.contour,
      exclusiveOthers: sub.exclusiveOthers,
      otherAreasHa: sub.otherAreasHa,
      contourHa: sub.contourHa,
    );
    if (error != null) {
      _showError(error);
      return;
    }
    context.pop(List<LatLng>.of(vm.drawingPoints));
  }

  /// Нарисованный контур при выходе пропадёт — спрашиваем.
  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Çizilgan maydon öçadi"),
        content: const Text("Qöyilgan nuqtalar saqlanmaydi. Çiqasizmi?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(AppStrings.buttonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
                foregroundColor: context.colors.destructive),
            child: const Text("Çiqiş"),
          ),
        ],
      ),
    );
    if (leave == true && mounted) _exit();
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(_vm);
    return PopScope(
      // «Назад» не уходит со страницы: закрывает карточку соседа, потом
      // спрашивает о точках и возвращает к просмотру карты.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (vm.showPlantationDialog) {
          vm.closePlantationDialog();
        } else if (vm.drawingPoints.isNotEmpty) {
          _confirmLeave();
        } else {
          _exit();
        }
      },
      child: Scaffold(
        backgroundColor: context.colors.background,
        appBar: CustomAppBarWidget(
          title: widget.subArea?.title ?? AppStrings.nearbyNewArea,
          canPop: true,
          // maybePop — чтобы сработал PopScope с подтверждением.
          onBackPressed: () => Navigator.of(context).maybePop(),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                onPressed: () =>
                    widget.subArea == null ? _onNext(vm) : _onDone(vm),
                icon: Icon(
                    widget.subArea == null
                        ? Icons.arrow_forward_rounded
                        : Icons.check_rounded,
                    size: 20),
                label: Text(widget.subArea == null ? "Keyingi" : "Tayyor"),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                ),
              ),
            )
          ],
        ),
        body: _buildMapStack(context, vm),
      ),
    );
  }

  Widget _buildMapStack(BuildContext context, CreateMapPageVm vm) {
    final d = AppMotion.of(context, AppMotion.normal);

    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: vm.currentLocation ?? vm.uzbLatLng,
            zoom: 10,
          ),
          onMapCreated: vm.onMapCreated,
          mapType: MapType.satellite,
          zoomControlsEnabled: false,
          polylines: vm.polylines,
          polygons: {
            ...vm.subAreaContext,
            ...vm.regionBoundaries,
            if (vm.arePolygonsVisible) ...vm.nearbyPolygons,
            ...vm.polygons,
          },
          markers: vm.markers,
          // Маркеры плантаций ссылаются на этот менеджер — без него
          // нативный слой их не рисует.
          clusterManagers: vm.clusterManagers,
          onCameraMove: vm.onClusterCameraMove,
          onCameraIdle: vm.onCameraIdle,
          onTap: vm.onTap,
        ),

        // Прицел в центре экрана (всегда виден)
        const CenterRulerWidget(),

        // Новая вершина встаёт ровно под прицелом — «поп» на этом месте,
        // пока нативный маркер под ним подгружает иконку.
        _VertexPop(count: vm.drawingPoints.length),

        Positioned.fill(
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedSwitcher(
                    duration: d,
                    child: _locationCapsule(context, vm) ??
                        const SizedBox.shrink(),
                  ),
                  AnimatedSwitcher(
                    duration: d,
                    child: _nearbyCapsule(context, vm),
                  ),
                  // Карточка выбранной плантации — выезжает снизу. Занимает
                  // остаток над панелью и прокручивается, если не влезла
                  // (360×640, ts 1,3, плашка GPS сверху).
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: SingleChildScrollView(
                        child: AnimatedSwitcher(
                          duration: d,
                          switchInCurve: AppMotion.easeOut,
                          switchOutCurve: AppMotion.easeOut,
                          transitionBuilder: (child, a) => FadeTransition(
                            opacity: a,
                            child: SlideTransition(
                              position: Tween(
                                begin: const Offset(0, 0.1),
                                end: Offset.zero,
                              ).animate(a),
                              child: child,
                            ),
                          ),
                          child: vm.showPlantationDialog &&
                                  vm.selectedPlantation != null
                              ? Padding(
                                  key: ValueKey(vm.selectedPlantation!.id),
                                  padding: const EdgeInsets.only(
                                      bottom: AppSpacing.ms),
                                  child: _buildPlantationCard(
                                      context, vm, vm.selectedPlantation!),
                                )
                              : const SizedBox(width: double.infinity),
                        ),
                      ),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _shake,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(
                        math.sin(_shake.value * math.pi * 6) *
                            6 *
                            (1 - _shake.value),
                        0,
                      ),
                      child: child,
                    ),
                    child: CreateMapPageButtonWidgets(vm: vm),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Плашка над картой: материал surface, текст читается над любым снимком.
  /// [live] — TalkBack зачитывает появление и смену плашки.
  Widget _capsule(BuildContext context,
      {required Key key, required Widget child, bool live = false}) {
    return Padding(
      key: key,
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        container: live,
        liveRegion: live,
        child: GlassSurface.surface(
          compact: true,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: child,
        ),
      ),
    );
  }

  /// Нет GPS: причина и кнопка, которая её устраняет. null — всё в порядке.
  Widget? _locationCapsule(BuildContext context, CreateMapPageVm vm) {
    // Участок: у плантации уже проверили в форме, GPS здесь не нужен.
    if (widget.subArea != null) return null;
    final problem = vm.locationProblem;
    if (problem == null) {
      if (vm.currentLocation != null) return null;
      if (vm.locationTimedOut && !vm.isLoading) {
        return _capsule(
          context,
          key: const ValueKey('timeout'),
          live: true,
          child: _problemRow(context, Icons.gps_off_rounded,
              "Joylaşuv aniqlanmadi", "Qayta urinish", vm.recheckLocation),
        );
      }
      return _capsule(
        context,
        key: const ValueKey('locating'),
        live: true,
        child: _spinnerRow(context, "Joylaşuv aniqlanmoqda…"),
      );
    }
    final (text, action) = switch (problem) {
      LocationProblem.serviceDisabled => ("Joylaşuv öçirilgan", "Yoqiş"),
      LocationProblem.denied => (
          "Joylaşuvga ruxsat berilmagan",
          "Ruxsat beriş"
        ),
      LocationProblem.deniedForever => (
          "Joylaşuvga ruxsat berilmagan",
          "Sozlamalar"
        ),
    };
    return _capsule(
      context,
      key: ValueKey(problem),
      live: true,
      child: _problemRow(context, Icons.location_off_rounded, text, action,
          vm.fixLocationProblem),
    );
  }

  Widget _problemRow(BuildContext context, IconData icon, String text,
      String action, VoidCallback onPressed) {
    final c = context.colors;
    return Row(
      children: [
        Icon(icon, size: 20, color: c.error),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: AppTypography.labelSmall(context)
                .copyWith(color: c.textPrimary),
          ),
        ),
        TextButton(onPressed: onPressed, child: Text(action)),
      ],
    );
  }

  Widget _nearbyCapsule(BuildContext context, CreateMapPageVm vm) {
    if (widget.subArea != null) return const SizedBox.shrink();
    if (vm.isLoadingNearby) {
      return _capsule(
        context,
        key: const ValueKey('loading'),
        child: _spinnerRow(context, 'Plantatsiyalar yuklanmoqda…'),
      );
    }
    if (vm.nearbyLoadFailed) {
      return _capsule(
        context,
        key: const ValueKey('failed'),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded,
                size: 20, color: context.colors.textSecondary),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                "Qöşni plantatsiyalar yuklanmadi",
                style: AppTypography.labelSmall(context)
                    .copyWith(color: context.colors.textPrimary),
              ),
            ),
            TextButton(
              onPressed: vm.loadNearbyPlantations,
              child: const Text("Qayta urinish"),
            ),
          ],
        ),
      );
    }
    return _capsule(
      context,
      key: const ValueKey('legend'),
      child: const Wrap(
        spacing: AppSpacing.ms,
        runSpacing: AppSpacing.xs,
        children: [
          MapLegendItem(color: MapColors.approved, label: AppStrings.approved),
          MapLegendItem(color: MapColors.pending, label: AppStrings.pending),
        ],
      ),
    );
  }

  Widget _spinnerRow(BuildContext context, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: context.colors.accent,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            style: AppTypography.labelSmall(context)
                .copyWith(color: context.colors.textPrimary),
          ),
        ),
      ],
    );
  }

  Widget _buildPlantationCard(
    BuildContext context,
    CreateMapPageVm vm,
    FormeMapPlantation plantation,
  ) {
    final c = context.colors;
    final name = plantation.farmerName?.trim() ?? '';
    final kontur = plantation.konturNumber.join(', ');
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: GlassSurface.surface(
          borderRadius: BorderRadius.circular(AppRadii.xl),
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.md, AppSpacing.xs, AppSpacing.xs, AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name.isNotEmpty
                          ? name
                          : AppStrings.plantationTitle(plantation.id),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.title(context)
                          .copyWith(color: c.textPrimary),
                    ),
                  ),
                  IconButton(
                    onPressed: vm.closePlantationDialog,
                    tooltip:
                        MaterialLocalizations.of(context).closeButtonTooltip,
                    icon: Icon(Icons.close_rounded, color: c.textSecondary),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.ms),
                child: LayoutBuilder(builder: (context, box) {
                  final w = (box.maxWidth - AppSpacing.md) / 2;
                  Widget cell(Widget child) => SizedBox(width: w, child: child);
                  return Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.ms,
                    children: [
                      cell(_figure(context, 'ID', '${plantation.id}')),
                      cell(_figure(
                        context,
                        'Maydon',
                        plantation.totalArea == null
                            ? "Körsatilmagan"
                            : formatHectares(plantation.totalArea!),
                      )),
                      cell(_figure(
                        context,
                        'Holat',
                        plantation.getStatusName(),
                        dot: plantation.isChecked
                            ? MapColors.approved
                            : MapColors.pending,
                      )),
                      if (kontur.trim().isNotEmpty)
                        cell(_figure(context, 'Kontur', kontur)),
                      cell(_figure(context, 'Nuqtalar',
                          '${plantation.coordinates.length} ta')),
                    ],
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Подпись сверху (caption), значение снизу (headlineSmall, табличные цифры).
  Widget _figure(BuildContext context, String label, String value,
      {Color? dot}) {
    final c = context.colors;
    final valueText = Text(
      value,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.headlineSmall(context).copyWith(
        color: c.textPrimary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // textSecondary, не Tertiary: на стекле Tertiary не дотягивает до 4.5:1.
        Text(label,
            style: AppTypography.caption(context)
                .copyWith(color: c.textSecondary)),
        const SizedBox(height: 2),
        dot == null
            ? valueText
            : Row(
                children: [
                  MapDot(color: dot),
                  const SizedBox(width: 6),
                  Flexible(child: valueText),
                ],
              ),
      ],
    );
  }
}

/// Вершина «встаёт» под прицелом и растворяется — дальше её
/// показывает нативный маркер VM. Играет только при добавлении точки.
class _VertexPop extends StatefulWidget {
  final int count;
  const _VertexPop({required this.count});

  @override
  State<_VertexPop> createState() => _VertexPopState();
}

class _VertexPopState extends State<_VertexPop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: AppMotion.normal,
  );

  @override
  void didUpdateWidget(_VertexPop old) {
    super.didUpdateWidget(old);
    if (widget.count > old.count && !MediaQuery.of(context).disableAnimations) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = CurvedAnimation(
      parent: _c,
      curve: const Interval(0, 0.6, curve: AppMotion.easeOut),
    );
    final fade = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(parent: _c, curve: const Interval(0.6, 1)),
    );
    return IgnorePointer(
      child: Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            if (!_c.isAnimating) return const SizedBox.shrink();
            return Opacity(
              opacity: fade.value,
              child: Transform.scale(
                scale: 0.2 + 0.8 * scale.value,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    // Цвет линии рисования — как у вершин VM.
                    color: MapColors.drawing,
                    shape: BoxShape.circle,
                    // Белое кольцо — как у вершин в прототипе, поверх спутника.
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
