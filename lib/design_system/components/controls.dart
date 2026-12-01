import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/adaptive_colors.dart';
import '../tokens/motion.dart';
import '../tokens/radii.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Переключатель iOS по Glisse: вкл — tint (#34C759/#30D158, решение
/// пользователя вместо 3:1), выкл — дорожка
/// --lg-track с рамкой controlBorder (≥3:1), выключенный — 35 %.
/// Зона нажатия не меньше 48 dp.
class AppSwitch extends StatelessWidget {
  final bool value;

  /// null — переключатель недоступен.
  final ValueChanged<bool>? onChanged;

  const AppSwitch({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: AppSpacing.minTouchTarget,
          minHeight: AppSpacing.minTouchTarget,
        ),
        child: Center(
          widthFactor: 1,
          // CupertinoSwitch без onChanged сам гасит до 0,5: × 0,7 = 0,35.
          child: Opacity(
            opacity: onChanged == null ? 0.7 : 1,
            child: CupertinoSwitch(
              value: value,
              onChanged: onChanged,
              activeTrackColor: c.tint,
              inactiveTrackColor: c.switchTrack,
              thumbColor: Colors.white,
              trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
                  s.contains(WidgetState.selected)
                      ? Colors.transparent
                      : c.controlBorder),
              trackOutlineWidth: const WidgetStatePropertyAll(1),
            ),
          ),
        ),
      ),
    );
  }
}

/// Строка «подпись + переключатель»: нажимается целиком, для
/// TalkBack — один узел.
class AppSwitchTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final EdgeInsetsGeometry padding;

  const AppSwitchTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onChanged != null;
    return MergeSemantics(
      child: InkWell(
        onTap: enabled ? () => onChanged!(!value) : null,
        child: Padding(
          padding: padding,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(
              children: [
                Expanded(
                  child: Opacity(
                    opacity: enabled ? 1 : 0.35,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyLarge(context)
                              .copyWith(color: c.textPrimary),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: AppTypography.secondary(context)
                                .copyWith(color: c.textTertiary),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppSwitch(value: value, onChanged: onChanged),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Статус в списках и карточках: цветная точка + нейтральный текст.
enum AppStatus { approved, pending, rejected, recheck, review }

class AppStatusChip extends StatelessWidget {
  final String label;
  final AppStatus status;

  /// Заливка; по умолчанию fieldFill — для чипа на карточке. На фоне
  /// страницы передать surface, иначе в светлой теме чип сливается.
  final Color? fill;

  /// Нейтральный чип-метка: иконка вместо цветной точки статуса
  /// ([status] тогда не влияет на цвет).
  final IconData? icon;

  const AppStatusChip({
    super.key,
    required this.label,
    required this.status,
    this.fill,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Текстовые варианты статусов: ≥4,5:1, точка заметна в обеих темах.
    final dot = switch (status) {
      AppStatus.approved => c.statusApprovedText,
      AppStatus.pending => c.statusPendingText,
      AppStatus.rejected => c.statusRejectedText,
      AppStatus.recheck => c.statusRecheckText,
      AppStatus.review => c.statusReviewText,
    };
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm + 2, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: fill ?? c.fieldFill,
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: 14, color: c.textSecondary)
          else
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelSmall(context)
                  .copyWith(color: c.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Сегменты по Glisse: капсула 32 dp, бегунок с кромкой controlBorder,
/// зона нажатия — вся полоса 48 dp. Порядок сегментов — порядок ключей.
/// С крупным шрифтом капсула растёт по строке, длинная подпись ужимается.
/// [selected] = null — ничего не выбрано, бегунка нет.
class AppSegmentedControl<T> extends StatelessWidget {
  final Map<T, String> segments;
  final T? selected;
  final ValueChanged<T> onChanged;

  /// Префикс каждого сегмента для TalkBack: «Plantatsiya turi, Boğ».
  final String? semanticLabel;

  /// Рамка `error` у дорожки — поле не прошло проверку.
  final bool hasError;

  const AppSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.semanticLabel,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final keys = segments.keys.toList();
    final n = keys.length;
    final index = selected == null ? -1 : keys.indexOf(selected as T);
    final label = AppTypography.secondary(context);
    final line = MediaQuery.textScalerOf(context).scale(label.fontSize!) *
        (label.height ?? 1);
    final track = line + 12 > 32 ? line + 12 : 32.0;
    return SizedBox(
      height: track + 16 > AppSpacing.minTouchTarget
          ? track + 16
          : AppSpacing.minTouchTarget,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: track,
            padding: const EdgeInsets.all(2),
            decoration: ShapeDecoration(
              shape: StadiumBorder(
                side: hasError
                    ? BorderSide(color: c.error, width: 1.5)
                    : BorderSide.none,
              ),
              color: c.segmentTrack,
            ),
            child: index < 0
                ? null
                : AnimatedAlign(
                    alignment:
                        Alignment(n == 1 ? 0 : index * 2 / (n - 1) - 1, 0),
                    duration: AppMotion.of(context, AppMotion.normal),
                    curve: AppMotion.easeOut,
                    child: FractionallySizedBox(
                      widthFactor: 1 / n,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: StadiumBorder(
                            side:
                                BorderSide(color: c.controlBorder, width: 0.5),
                          ),
                          color: c.segmentThumb,
                          shadows: const [
                            BoxShadow(
                              color: Color(0x1F000000),
                              blurRadius: 8,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
          Row(
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    inMutuallyExclusiveGroup: true,
                    label: semanticLabel == null
                        ? null
                        : '$semanticLabel, ${segments[keys[i]]}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (i == index) return;
                        HapticFeedback.selectionClick();
                        onChanged(keys[i]);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            // Текст уже в label выше — не читать дважды.
                            child: ExcludeSemantics(
                              excluding: semanticLabel != null,
                              child: Text(
                                segments[keys[i]]!,
                                maxLines: 1,
                                style: label.copyWith(
                                  fontWeight: i == index
                                      ? FontWeight.w500
                                      : FontWeight.w400,
                                  color: i == index
                                      ? c.textPrimary
                                      : c.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
