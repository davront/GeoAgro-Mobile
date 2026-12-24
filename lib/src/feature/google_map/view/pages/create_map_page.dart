import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../map_geometry.dart';
import '../../sub_area_request.dart';
import '../../vm/create_map_page_vm.dart';
import '../widgets/drawing_overlay.dart';
import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/core/widgets/gps_required_banner.dart';

/// Контур новой плантации рисуют на карте «Yaqin plantatsiyalar»
/// (ContourDrawingLayer) — карта там одна, не пересоздаётся.
final mapPageVM = ChangeNotifierProvider.autoDispose<CreateMapPageVm>((ref) {
  return CreateMapPageVm();
});

/// Своя модель для участка: страница «рядом» с контуром остаётся открытой
/// под формой, и общий провайдер затёр бы её точки и контроллер карты.
final subAreaMapVM = ChangeNotifierProvider.autoDispose<CreateMapPageVm>((ref) {
  return CreateMapPageVm();
});

/// Участок внутри плантации (GA-32), открыт маршрутом `/subAreaDraw`;
/// «Tayyor» возвращает точки через pop.
class CreateMapPage extends ConsumerStatefulWidget {
  final SubAreaRequest subArea;

  const CreateMapPage({super.key, required this.subArea});

  @override
  ConsumerState<CreateMapPage> createState() => _CreateMapPageState();
}

class _CreateMapPageState extends ConsumerState<CreateMapPage>
    with SingleTickerProviderStateMixin {
  // Тряска нижней панели при ошибке валидации (≈6 dp, 3 цикла).
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: AppMotion.page,
  );

  @override
  void initState() {
    super.initState();
    // До onMapCreated: карта открывается сразу на плантации.
    ref.read(subAreaMapVM).configureSubArea(widget.subArea);
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _showError(String message) {
    HapticFeedback.heavyImpact();
    if (!MediaQuery.of(context).disableAnimations) _shake.forward(from: 0);
    AppSnackBar.error(context, message: message);
  }

  /// Те же проверки, что делает бэк; точки — в форму.
  void _onDone(CreateMapPageVm vm) {
    final sub = widget.subArea;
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

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(subAreaMapVM);
    return PopScope(
      canPop: !vm.hasUnsavedPoints,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirmDrawingLeave(context) && context.mounted) {
          context.pop();
        }
      },
      child: Scaffold(
        backgroundColor: context.colors.background,
        appBar: CustomAppBarWidget(
          title: widget.subArea.title,
          canPop: true,
          // maybePop — чтобы сработал PopScope с подтверждением.
          onBackPressed: () => Navigator.of(context).maybePop(),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                onPressed: () => _onDone(vm),
                icon: const Icon(Icons.check_rounded, size: 20),
                label: const Text("Tayyor"),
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
        body: GpsRequiredBanner(
            child: Stack(
          children: [
            GoogleMap(
              initialCameraPosition: vm.initialCamera,
              onMapCreated: vm.onMapCreated,
              mapType: MapType.satellite,
              zoomControlsEnabled: false,
              polylines: vm.polylines,
              polygons: {...vm.subAreaContext, ...vm.polygons},
              markers: vm.markers,
              clusterManagers: vm.clusterManagers,
              onCameraMove: vm.onClusterCameraMove,
              onCameraIdle: vm.onCameraIdle,
              onTap: vm.onTap,
            ),
            DrawingOverlay(vm: vm, shake: _shake, contour: false),
          ],
        )),
      ),
    );
  }
}

/// Нарисованные точки при выходе пропадут — спрашиваем. true — выйти.
Future<bool> confirmDrawingLeave(BuildContext context) async {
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
          style:
              TextButton.styleFrom(foregroundColor: context.colors.destructive),
          child: const Text("Çiqiş"),
        ),
      ],
    ),
  );
  return leave == true;
}
