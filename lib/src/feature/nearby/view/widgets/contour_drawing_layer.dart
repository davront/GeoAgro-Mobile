import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';

import '../../../../core/routes/app_route_names.dart';
import '../../../../data/model/plantation/nearby_plantation_model.dart';
import '../../../google_map/view/pages/create_map_page.dart';
import '../../../google_map/view/widgets/drawing_overlay.dart';
import '../../../google_map/vm/create_map_page_vm.dart';

/// Рисование новой плантации поверх карты «Yaqin plantatsiyalar»: карта
/// та же, не пересоздаётся. «Keyingi» и «назад» — из шапки страницы через
/// [ContourDrawingLayerState.next] и [ContourDrawingLayerState.back].
class ContourDrawingLayer extends ConsumerStatefulWidget {
  final GoogleMapController controller;
  final CameraPosition? camera;

  /// Соседи, уже показанные на карте, — видны сразу, без ожидания запроса.
  final List<NearbyPlantation> neighbours;

  /// Выход из рисования обратно к просмотру карты.
  final VoidCallback onClose;

  const ContourDrawingLayer({
    super.key,
    required this.controller,
    required this.camera,
    required this.neighbours,
    required this.onClose,
  });

  @override
  ConsumerState<ContourDrawingLayer> createState() =>
      ContourDrawingLayerState();
}

class ContourDrawingLayerState extends ConsumerState<ContourDrawingLayer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // Тряска нижней панели при ошибке валидации (≈6 dp, 3 цикла).
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: AppMotion.page,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // После кадра: attachMap уведомляет страницу, которая сейчас строится.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(mapPageVM)
        ..attachMap(
          widget.controller,
          camera: widget.camera,
          neighbours: widget.neighbours,
        )
        ..getCurrentLocation();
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
    if (state != AppLifecycleState.resumed) return;
    final vm = ref.read(mapPageVM);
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

  /// «Назад»: закрывает карточку соседа, потом спрашивает о точках и
  /// возвращает к просмотру карты.
  Future<void> back() async {
    final vm = ref.read(mapPageVM);
    if (vm.showPlantationDialog) {
      vm.closePlantationDialog();
    } else if (!vm.hasUnsavedPoints || await confirmDrawingLeave(context)) {
      if (mounted) widget.onClose();
    }
  }

  // Второй тап «Keyingi» во время перехода открыл бы форму дважды.
  bool _navigating = false;

  Future<void> next() async {
    final vm = ref.read(mapPageVM);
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
    // Момент GPS-проверки (antifraud), до выбора фермера: тот может занять
    // минуты, а сабмит формы — случиться ещё позже, офлайн.
    final collectedAt = DateTime.now().toIso8601String();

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
      "collectedAt": collectedAt,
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

  @override
  Widget build(BuildContext context) {
    return DrawingOverlay(
      vm: ref.watch(mapPageVM),
      shake: _shake,
      contour: true,
    );
  }
}
