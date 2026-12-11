import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

// Inset-grouped building blocks shared by the tasks and profile screens.
// ponytail: section-local until the lead moves them to design_system/components.

const tabular = [FontFeature.tabularFigures()];

/// Header above a grouped block: sentence case, textTertiary.
class GroupedHeader extends StatelessWidget {
  final String text;

  const GroupedHeader(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
            AppSpacing.cardPadding, 0, AppSpacing.cardPadding, 8.r),
        child: Semantics(
          header: true,
          child: Text(
            text,
            style: AppTypography.secondary(context)
                .copyWith(color: context.colors.textTertiary),
          ),
        ),
      );
}

class GroupedDivider extends StatelessWidget {
  final double indent;

  const GroupedDivider({super.key, required this.indent});

  @override
  Widget build(BuildContext context) => Divider(
        height: 0.5,
        thickness: 0.5,
        indent: indent,
        color: context.colors.cardDivider,
      );
}

/// surfaceVariant block, radius 24, rows split by a hairline that starts
/// at the row text ([dividerIndent]), not at the card edge.
class GroupedSection extends StatelessWidget {
  final String? header;
  final String? footer;
  final List<Widget> children;
  final double? dividerIndent;

  /// Фон блока; в шторке (фон surfaceVariant) — background, иначе сливается.
  final Color? color;

  const GroupedSection({
    super.key,
    this.header,
    this.footer,
    required this.children,
    this.dividerIndent,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final indent = dividerIndent ?? AppSpacing.cardPadding;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null) GroupedHeader(header!),
        Material(
          color: color ?? c.surfaceVariant,
          borderRadius: BorderRadius.circular(AppRadii.card),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) GroupedDivider(indent: indent),
                children[i],
              ],
            ],
          ),
        ),
        if (footer != null)
          Padding(
            padding: EdgeInsets.fromLTRB(
                AppSpacing.cardPadding, 8.r, AppSpacing.cardPadding, 0),
            child: Text(
              footer!,
              style: AppTypography.caption(context)
                  .copyWith(color: c.textTertiary),
            ),
          ),
      ],
    );
  }
}

/// One row: leading icon, title (+ subtitle), right-aligned value, trailing.
class GroupedRow extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String? subtitle;
  final String? value;
  final Color? valueColor;
  final FontWeight? valueWeight;

  /// Телефон, дата: значение не переносится.
  final bool valueNoWrap;
  final Widget? trailing;
  final bool chevron;
  final VoidCallback? onTap;

  const GroupedRow({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.valueColor,
    this.valueWeight,
    this.valueNoWrap = false,
    this.trailing,
    this.chevron = false,
    this.onTap,
  });

  /// Divider indent for rows with an [icon]: cardPadding + 22 icon + 14 gap.
  // Отступ строки — AppSpacing.cardPadding, иконка 22 dp без .r: на
  // 360×640 .r её уменьшает, а текст с ts растёт.
  static double get iconIndent => AppSpacing.cardPadding + 22 + 14.r;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final titleText = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style:
              AppTypography.bodyLarge(context).copyWith(color: c.textPrimary),
        ),
        if (subtitle != null) ...[
          SizedBox(height: 2.r),
          Text(
            subtitle!,
            style:
                AppTypography.caption(context).copyWith(color: c.textTertiary),
          ),
        ],
      ],
    );

    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      child: Padding(
        padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.cardPadding, vertical: 12.r),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 22, color: c.accent),
              SizedBox(width: 14.r),
            ],
            Expanded(
              child: value == null
                  ? titleText
                  : LayoutBuilder(
                      builder: (context, box) =>
                          _withValue(context, box.maxWidth, titleText),
                    ),
            ),
            if (trailing != null) ...[SizedBox(width: 8.r), trailing!],
            if (chevron) ...[
              SizedBox(width: 4.r),
              Icon(Icons.chevron_right_rounded,
                  size: 22.r, color: c.textTertiary),
            ],
          ],
        ),
      ),
    );

    return onTap == null
        ? row
        : InkWell(onTap: onTap, child: Semantics(button: true, child: row));
  }

  /// Значение занимает свою ширину (до 60 % строки, но не меньше самого
  /// длинного слова), остальное — заголовку. Так короткое значение не
  /// сжимает заголовок, а длинное переносится по словам, не посреди слова.
  Widget _withValue(BuildContext context, double maxWidth, Widget titleText) {
    final style = DefaultTextStyle.of(context).style.merge(
          AppTypography.bodyLarge(context).copyWith(
            color: valueColor ?? context.colors.textTertiary,
            fontWeight: valueWeight,
            fontFeatures: tabular,
          ),
        );
    final text = valueNoWrap ? value!.replaceAll(' ', ' ') : value!;
    final scaler = MediaQuery.textScalerOf(context);
    double widthOf(String s) {
      final p = TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      final w = p.width;
      p.dispose();
      return w;
    }

    final gap = 12.r;
    final longestWord = text.split(' ').map(widthOf).fold<double>(0, math.max);
    // Заголовку оставляем хотя бы 72 dp.
    final valueMax = math.max(
      0.0,
      math.min(math.max(maxWidth * 0.6, longestWord), maxWidth - gap - 72),
    );
    return Row(
      children: [
        Expanded(child: titleText),
        SizedBox(width: gap),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: valueMax),
          // Неразрывное значение при нехватке места чуть ужимаем, а не рвём
          // посреди символа.
          child: valueNoWrap
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(text, maxLines: 1, style: style),
                )
              : Text(text, textAlign: TextAlign.right, style: style),
        ),
      ],
    );
  }
}

/// Static placeholder bar for skeletons (shimmer is invisible on white cards).
class SkeletonBar extends StatelessWidget {
  final double width;
  final double height;

  const SkeletonBar({super.key, required this.width, this.height = 12});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height.r,
        decoration: BoxDecoration(
          color: context.colors.highlight,
          borderRadius: BorderRadius.circular(6.r),
        ),
      );
}

/// Fade + 8 dp rise, 30 ms after the previous item; only the first 10 items.
/// Those are kept alive so they don't replay when scrolled back into view.
class StaggeredEntrance extends StatefulWidget {
  final int index;
  final Widget child;

  const StaggeredEntrance(
      {super.key, required this.index, required this.child});

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: AppMotion.normal);
  late final Animation<double> _t =
      CurvedAnimation(parent: _c, curve: AppMotion.easeOut);
  bool _started = false;

  bool get _animates => widget.index < 10;

  @override
  bool get wantKeepAlive => _animates;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!_animates || MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      Future.delayed(Duration(milliseconds: 30 * widget.index), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FadeTransition(
      opacity: _t,
      child: AnimatedBuilder(
        animation: _t,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, 8 * (1 - _t.value)),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Capsule filter: grey fill, accent fill when on; the count rolls.
class FilterPill extends StatelessWidget {
  final String label;

  /// null — без счётчика.
  final int? count;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const FilterPill({
    super.key,
    required this.label,
    this.count,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.onAccent : c.textPrimary;
    final dim = selected ? c.onAccent : c.textSecondary;
    final style = AppTypography.secondary(context)
        .copyWith(fontWeight: FontWeight.w500, color: fg);
    // Капсула 36 dp, зона нажатия — вся полоса 48 dp.
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          height: AppSpacing.minTouchTarget,
          child: Center(
            child: AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.fast),
              curve: AppMotion.easeOut,
              height: 36,
              padding: EdgeInsets.symmetric(horizontal: 14.r),
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                // Полоса лежит на фоне #F2F2F7 = fieldFill, поэтому highlight.
                color: selected ? c.accentFill : c.highlight,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: fg),
                    SizedBox(width: 6.r),
                  ],
                  Text(label, style: style),
                  if (count != null) ...[
                    SizedBox(width: 6.r),
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: count!.toDouble()),
                      duration: AppMotion.of(context, AppMotion.normal),
                      curve: AppMotion.easeOut,
                      builder: (_, v, __) => Text(
                        '${v.round()}',
                        style:
                            style.copyWith(color: dim, fontFeatures: tabular),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
