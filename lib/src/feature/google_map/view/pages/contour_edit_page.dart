import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';

import '../../../../core/widgets/custom_app_bar_widget.dart';
import '../../contour_edit_request.dart';
import '../../vm/create_map_page_vm.dart';
import '../widgets/drawing_overlay.dart';
import 'create_map_page.dart' show confirmDrawingLeave;

final contourEditVM =
    ChangeNotifierProvider.autoDispose<CreateMapPageVm>((ref) {
  return CreateMapPageVm();
});

/// Перерисовка контура плантации (необязательна): начинается с прежнего
/// контура, проверки те же, что при создании — GPS у плантации, без
/// самопересечения и наложения на соседей. «Tayyor» возвращает точки.
class ContourEditPage extends ConsumerStatefulWidget {
  final ContourEditRequest request;

  const ContourEditPage({super.key, required this.request});

  @override
  ConsumerState<ContourEditPage> createState() => _ContourEditPageState();
}

class _ContourEditPageState extends ConsumerState<ContourEditPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: AppMotion.page,
  );
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // До onMapCreated: карта открывается сразу на плантации.
    ref.read(contourEditVM).configureContourEdit(
          plantationId: widget.request.plantationId,
          contour: widget.request.contour,
        );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(contourEditVM).getCurrentLocation();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shake.dispose();
    super.dispose();
  }

  // Вернулись из настроек — пробуем GPS снова.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final vm = ref.read(contourEditVM);
    if (vm.locationProblem == LocationProblem.denied) return;
    if (vm.locationProblem != null || vm.currentLocation == null) {
      vm.recheckLocation();
    }
  }

  Future<void> _onDone(CreateMapPageVm vm) async {
    if (_checking) return;
    _checking = true;
    final String? error;
    try {
      error = await vm.validateContour();
    } finally {
      _checking = false;
    }
    if (!mounted) return;
    if (error != null) {
      HapticFeedback.heavyImpact();
      if (!MediaQuery.of(context).disableAnimations) _shake.forward(from: 0);
      AppSnackBar.error(context, message: error);
      return;
    }
    context.pop(List<LatLng>.of(vm.drawingPoints));
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(contourEditVM);
    return PopScope(
      canPop: !vm.hasUnsavedPoints && !vm.showPlantationDialog,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (vm.showPlantationDialog) {
          vm.closePlantationDialog();
        } else if (await confirmDrawingLeave(context) && context.mounted) {
          context.pop();
        }
      },
      child: Scaffold(
        backgroundColor: context.colors.background,
        appBar: CustomAppBarWidget(
          title: "Plantatsiya çegarasi",
          canPop: true,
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
            ),
          ],
        ),
        body: Stack(
          children: [
            GoogleMap(
              initialCameraPosition: vm.initialCamera,
              onMapCreated: vm.onMapCreated,
              mapType: MapType.satellite,
              zoomControlsEnabled: false,
              polylines: vm.polylines,
              polygons: {
                ...vm.regionBoundaries,
                if (vm.arePolygonsVisible) ...vm.nearbyPolygons,
                ...vm.polygons,
              },
              markers: vm.markers,
              clusterManagers: vm.clusterManagers,
              onCameraMove: vm.onClusterCameraMove,
              onCameraIdle: vm.onCameraIdle,
              onTap: vm.onTap,
            ),
            DrawingOverlay(vm: vm, shake: _shake, contour: true),
          ],
        ),
      ),
    );
  }
}
