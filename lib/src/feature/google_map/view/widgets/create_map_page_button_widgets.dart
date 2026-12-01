import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import 'package:agro_employee_public/design_system/components/glass.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import '../../vm/create_map_page_vm.dart';

/// Нижняя панель рисования: площадь над рядом, в ряду
/// местоположение · «+» · отмена. «+» всегда по центру — под прицелом.
class CreateMapPageButtonWidgets extends StatelessWidget {
  final CreateMapPageVm vm;
  const CreateMapPageButtonWidgets({super.key, required this.vm});

  /// Точку видно только на карте — TalkBack о ней говорит отдельно.
  void _announce(BuildContext context, String message) {
    SemanticsService.sendAnnouncement(
        View.of(context), message, Directionality.of(context));
  }

  Future<void> _addPoint(BuildContext context) async {
    final added = await vm.addPointAtRulerPosition();
    if (added && context.mounted) {
      _announce(context, "Nuqta ${vm.drawingPoints.length} qöşildi");
    }
  }

  void _removePoint(BuildContext context) {
    vm.removeLastPoint();
    _announce(context, "Oxirgi nuqta öçirildi");
  }

  @override
  Widget build(BuildContext context) {
    final d = AppMotion.of(context, AppMotion.fast);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Площадь — появляется, когда точек достаточно для полигона
        AnimatedSwitcher(
          duration: d,
          child: vm.drawingPoints.length >= 3
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _AreaCapsule(area: vm.getPolygonArea()),
                )
              : const SizedBox.shrink(),
        ),
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: GlassIconButton(
                  icon: Icons.my_location_rounded,
                  tooltip: 'Joylaşuvim',
                  size: 52,
                  loading: vm.isLoading,
                  onPressed: vm.recheckLocation,
                ),
              ),
            ),
            const SizedBox(width: 16),
            // Без GPS-фикса точки ставить бессмысленно — проверка не пройдёт.
            _AddPointButton(
              onPressed:
                  vm.currentLocation == null ? null : () => _addPoint(context),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: AnimatedSwitcher(
                  duration: d,
                  child: vm.drawingPoints.isNotEmpty
                      ? GlassIconButton(
                          size: 52,
                          icon: Icons.undo_rounded,
                          tooltip: "Oxirgi nuqtani öçiriş",
                          onPressed: () => _removePoint(context),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _AreaCapsule extends StatelessWidget {
  final double area;
  const _AreaCapsule({required this.area});

  @override
  Widget build(BuildContext context) {
    const height = 44.0;
    // Диктору — итоговая площадь один раз, а не каждый кадр прокрутки.
    return Semantics(
      container: true,
      liveRegion: true,
      label: formatHectares(area),
      child: ExcludeSemantics(child: _capsule(context, height)),
    );
  }

  Widget _capsule(BuildContext context, double height) {
    return GlassSurface.surface(
      compact: true,
      borderRadius: BorderRadius.circular(height / 2),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: SizedBox(
        height: height,
        child: Center(
          widthFactor: 1,
          // Значение «прокатывается» к новой площади после каждой точки.
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: area),
            duration: AppMotion.of(context, AppMotion.normal),
            curve: AppMotion.easeOut,
            builder: (context, value, _) => Text(
              formatHectares(value),
              style: AppTypography.headlineSmall(context).copyWith(
                color: context.colors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Главная кнопка «+» — залитый зелёный круг, сжимается при нажатии.
class _AddPointButton extends StatefulWidget {
  final VoidCallback? onPressed;
  const _AddPointButton({required this.onPressed});

  @override
  State<_AddPointButton> createState() => _AddPointButtonState();
}

class _AddPointButtonState extends State<_AddPointButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    const size = 56.0;
    final c = context.colors;
    return Semantics(
      button: true,
      enabled: widget.onPressed != null,
      child: Tooltip(
        message: "Nuqta qöşiş",
        child: Opacity(
          opacity: widget.onPressed == null ? 0.35 : 1,
          child: AnimatedScale(
            scale: _pressed ? 0.97 : 1,
            duration: AppMotion.of(context, AppMotion.instant),
            curve: AppMotion.easeOut,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: c.glassShadow,
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Material(
                color: c.accentFill,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: widget.onPressed,
                  onHighlightChanged: (v) => setState(() => _pressed = v),
                  child: SizedBox.square(
                    dimension: size,
                    child: Icon(Icons.add_rounded, size: 28, color: c.onAccent),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
