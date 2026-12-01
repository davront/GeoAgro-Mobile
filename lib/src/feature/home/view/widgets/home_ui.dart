import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shimmer/shimmer.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';

/// Общие кусочки вида для списков раздела «Uy sahifasi»: grouped-строка,
/// появление списка лесенкой, skeleton и пустое состояние.

bool reduceMotion(BuildContext context) =>
    MediaQuery.of(context).disableAnimations;

/// Fade + подъём на 8 dp при первом показе, задержка 30 мс на индекс.
class StaggerIn extends StatefulWidget {
  final int index;
  final bool enabled;
  final Widget child;

  const StaggerIn({
    super.key,
    required this.index,
    required this.child,
    this.enabled = true,
  });

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: AppMotion.page,
  );
  late final Animation<double> _t =
      CurvedAnimation(parent: _c, curve: AppMotion.easeOut);

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) {
      _c.value = 1;
      return;
    }
    Future.delayed(Duration(milliseconds: 30 * widget.index), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) _c.value = 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _t,
      child: AnimatedBuilder(
        animation: _t,
        child: widget.child,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, 8 * (1 - _t.value)),
          child: child,
        ),
      ),
    );
  }
}

/// Одна строка inset-grouped блока: скругляет внешние углы блока и рисует
/// волосяную линию над строкой (от текста, не от края).
class GroupedTile extends StatelessWidget {
  final bool first;
  final bool last;
  final Widget child;
  final VoidCallback? onTap;
  final double dividerIndent;

  const GroupedTile({
    super.key,
    required this.first,
    required this.last,
    required this.child,
    this.onTap,
    this.dividerIndent = 16,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const r = Radius.circular(AppRadii.card);
    return Material(
      color: c.surfaceVariant,
      // Сглаживание нужно только скруглённым углам: на прямых стыках
      // средних строк оно даёт волосяной шов на всю ширину (заметен в dark).
      clipBehavior: first || last ? Clip.antiAlias : Clip.hardEdge,
      borderRadius: BorderRadius.vertical(
        top: first ? r : Radius.zero,
        bottom: last ? r : Radius.zero,
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!first)
              Padding(
                padding: EdgeInsets.only(left: dividerIndent, right: 16),
                child:
                    Divider(height: 0.5, thickness: 0.5, color: c.cardDivider),
              ),
            child,
          ],
        ),
      ),
    );
  }
}

/// Spacing для списка под стеклянной панелью вкладок.
EdgeInsets listPadding(BuildContext context, {double top = 8}) =>
    EdgeInsets.fromLTRB(AppSpacing.screenPadding, top, AppSpacing.screenPadding,
        MediaQuery.paddingOf(context).bottom + 24);

/// Спокойный skeleton списка: один grouped-блок, общая мягкая волна.
class PlantationSkeletonList extends StatelessWidget {
  final int rows;
  const PlantationSkeletonList({super.key, this.rows = 6});

  static const _name = [0.55, 0.62, 0.48, 0.58, 0.44, 0.6];
  static const _sub = [0.7, 0.8, 0.66, 0.72, 0.78, 0.64];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget bar(double h, {double? w, double? f}) {
      final box = Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: c.highlight,
          borderRadius: BorderRadius.circular(6),
        ),
      );
      return f == null
          ? box
          : FractionallySizedBox(
              alignment: Alignment.centerLeft, widthFactor: f, child: box);
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: listPadding(context),
      children: [
        ExcludeSemantics(
          child: Column(
            children: List.generate(rows, (i) {
              final k = i % _name.length;
              // Карточки как в списке (PlantationListOrGridWidget).
              return Padding(
                padding: EdgeInsets.only(top: i > 0 ? AppSpacing.sm : 0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.surfaceVariant,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                  ),
                  child: Shimmer.fromColors(
                    enabled: !reduceMotion(context),
                    baseColor: c.highlight,
                    highlightColor: c.shimmerHighlight,
                    period: const Duration(milliseconds: 1400),
                    child: Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: 16, vertical: 18.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(child: bar(16, f: _name[k])),
                            const SizedBox(width: 24),
                            bar(16, w: 64),
                          ]),
                          const SizedBox(height: 12),
                          bar(13, f: _sub[k]),
                          const SizedBox(height: 12),
                          Row(children: [
                            bar(8, w: 8),
                            const SizedBox(width: 8),
                            bar(11, w: 110),
                          ]),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

/// Пустое/информационное состояние на всю высоту — прокручивается, чтобы
/// pull-to-refresh работал и здесь.
class FullHeightScroll extends StatelessWidget {
  final Widget child;
  const FullHeightScroll({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(height: constraints.maxHeight, child: child),
      ),
    );
  }
}

/// Crossfade между состояниями (skeleton → контент), мгновенно без анимаций.
class StateSwitcher extends StatelessWidget {
  final String state;
  final Widget child;
  const StateSwitcher({super.key, required this.state, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.normal),
      switchInCurve: AppMotion.easeOut,
      switchOutCurve: AppMotion.easeOut,
      child: KeyedSubtree(key: ValueKey(state), child: child),
    );
  }
}
