import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:agro_employee_public/design_system/components/glass.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/core/utils/area_format.dart';

import '../../../../data/model/plantation/forme_map_model.dart';
import '../../map_colors.dart';
import '../../map_geometry.dart';
import '../../sub_area_request.dart';
import '../../vm/create_map_page_vm.dart';
import 'center_ruler_widget.dart';
import 'create_map_page_button_widgets.dart';

/// Всё, что лежит поверх карты при рисовании: прицел, плашки GPS и
/// соседей, карточка соседа, панель кнопок. Карта — у владельца: своя у
/// участка, общая со страницей «рядом» у контура.
class DrawingOverlay extends StatelessWidget {
  final CreateMapPageVm vm;

  /// Тряска нижней панели при ошибке валидации.
  final Animation<double> shake;

  /// Контур новой плантации: плашки GPS и соседей. false — участок.
  final bool contour;

  const DrawingOverlay({
    super.key,
    required this.vm,
    required this.shake,
    required this.contour,
  });

  @override
  Widget build(BuildContext context) {
    final d = AppMotion.of(context, AppMotion.normal);
    return Stack(
      children: [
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
                  if (vm.subArea case final sub?)
                    SubAreaSummary(
                      request: sub,
                      drawnHa: vm.drawingPoints.length >= 3
                          ? polygonAreaHa(vm.drawingPoints)
                          : null,
                    ),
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
                    animation: shake,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(
                        math.sin(shake.value * math.pi * 6) *
                            6 *
                            (1 - shake.value),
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
    if (!contour) return null;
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
    if (!contour) return const SizedBox.shrink();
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

/// Площади при рисовании участка: сколько в плантации, сколько занято
/// другими, что ввели и что рисуется сейчас. Перебор виден сразу, до
/// «Tayyor».
class SubAreaSummary extends StatelessWidget {
  final SubAreaRequest request;

  /// Площадь рисунка; null — точек пока меньше трёх.
  final double? drawnHa;

  const SubAreaSummary({super.key, required this.request, this.drawnHa});

  /// Полсотки: в подписи два знака, разница меньше не видна.
  static const _eps = 0.005;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final drawn = drawnHa;
    final entered = request.enteredHa;
    final free = request.freeHa(drawn ?? 0);
    final overEntered =
        drawn != null && entered != null && drawn - entered > _eps;
    final overTotal = free < -_eps;

    Widget row(String label, String value, {Color? color, bool bold = false}) {
      final style = AppTypography.labelSmall(context).copyWith(
        color: color ?? c.textPrimary,
        fontWeight: bold ? FontWeight.w600 : null,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: style.copyWith(
                      color: color ?? c.textSecondary,
                      fontWeight: FontWeight.normal)),
            ),
            Text(value, style: style),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        container: true,
        liveRegion: overEntered || overTotal,
        child: GlassSurface.surface(
          compact: true,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                row("Plantatsiya maydoni", formatHectares(request.contourHa)),
                if (request.otherAreasHa > _eps)
                  row("Boşqa maydonlar", formatHectares(request.otherAreasHa)),
                if (entered != null) row("Kiritilgan", formatHectares(entered)),
                row(
                  "Çizilgan",
                  drawn == null ? "—" : formatHectares(drawn),
                  color: overEntered ? c.statusPendingText : null,
                  bold: true,
                ),
                if (overEntered)
                  row("Kiritilgandan köp",
                      "+${formatHectares(drawn - entered)}",
                      color: c.statusPendingText),
                row(
                  overTotal ? "Plantatsiyadan oşib ketdi" : "Böş qoldi",
                  formatHectares(free.abs()),
                  color: overTotal ? c.error : null,
                  bold: overTotal,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
