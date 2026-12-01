import 'dart:async';
import 'dart:math' as math;

import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';

/// Мелкие общие куски редизайна раздела «Fermerlar»: аватар-инициалы,
/// поле поиска, появление строк, нажатие, катящиеся числа, растущие полосы,
/// тряска при ошибке. Всё уважает `disableAnimations`.

bool farmerReduceMotion(BuildContext context) =>
    MediaQuery.of(context).disableAnimations;

// Числа с разделителями разрядов: «12 345», «1 234,5 ga».
final _intFormat = NumberFormat.decimalPattern('uz');
final _oneDecimal = NumberFormat('#,##0.0', 'uz');

String farmerInt(num v) => _intFormat.format(v.round());
String farmerHectares(num v) => formatHectares(v);
String farmerOneDecimal(num v) => _oneDecimal.format(v);

/// «Ism Familiya (login)»; без имени fullName = логин — тогда только логин.
String farmerCreatorLabel(String fullName, String username) {
  final name = fullName.trim();
  return name.isEmpty || name == username ? username : "$name ($username)";
}

/// Заливка вещей внутри белой/тёмной карточки (кнопки, плейсхолдеры, дорожки).
Color farmerInnerFill(BuildContext context) => context.colors.fieldFill;

const _tabular = [FontFeature.tabularFigures()];

/// Плоская карточка inset-grouped списка.
BoxDecoration farmerCardDecoration(BuildContext context) => BoxDecoration(
      color: context.colors.surfaceVariant,
      borderRadius: BorderRadius.circular(AppRadii.card),
    );

// ─── Avatar ───────────────────────────────────────────────

/// Общий Hero-тег аватара фермера: статистика → плантации фермера.
Object farmerAvatarHeroTag(int farmerId) => 'farmer-avatar-$farmerId';

/// Кружок с инициалами ("Bobur Agro F/X" → "BA").
class FarmerAvatar extends StatelessWidget {
  final String? name;
  final double size;
  final Object? heroTag;

  const FarmerAvatar({super.key, this.name, this.size = 44, this.heroTag});

  static String initials(String? name) {
    // Ведущую пунктуацию снимаем: «Oltin Vodiy…» → «OV», а не «VB».
    final words = (name ?? '')
        .split(RegExp(r'\s+'))
        .map((w) => w.replaceFirst(RegExp(r'^[^\p{L}\d]+', unicode: true), ''))
        .where((w) => w.isNotEmpty)
        .take(2);
    return words.map((w) => w[0]).join().toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = initials(name);
    final avatar = ExcludeSemantics(
      child: Container(
        width: size.r,
        height: size.r,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.tintWash,
          shape: BoxShape.circle,
        ),
        child: text.isEmpty
            ? Icon(Icons.person_rounded, size: size.r * 0.5, color: c.accent)
            : Text(
                text,
                maxLines: 1,
                style: TextStyle(
                  fontSize: size.r * 0.38,
                  fontWeight: FontWeight.w600,
                  color: c.accent,
                ),
              ),
      ),
    );
    if (heroTag == null) return avatar;
    return Hero(tag: heroTag!, child: avatar);
  }
}

/// "INN" маленькими акцентными буквами + номер табличными цифрами.
class FarmerInnLine extends StatelessWidget {
  final String inn;

  const FarmerInnLine({super.key, required this.inn});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          AppStrings.fieldInn,
          style: AppTypography.labelSmall(context).copyWith(
            fontWeight: FontWeight.w700,
            color: context.colors.accent,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            inn,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.secondary(context).copyWith(
              color: context.colors.textPrimary,
              fontFeatures: _tabular,
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Search field ─────────────────────────────────────────

/// Капсула поиска по INN: лупа, поле, крестик очистки и круглая кнопка
/// «искать» (спиннер, пока идёт запрос).
class FarmerSearchField extends StatelessWidget {
  final TextEditingController controller;
  final bool isSearching;
  final VoidCallback onSearch;
  final VoidCallback onClear;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? errorText;
  final String hintText;

  const FarmerSearchField({
    super.key,
    required this.controller,
    required this.isSearching,
    required this.onSearch,
    required this.onClear,
    this.onChanged,
    this.onSubmitted,
    this.errorText,
    this.hintText = "INN",
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fieldStyle = AppTypography.bodyLarge(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.only(left: 14, right: 2),
          decoration: BoxDecoration(
            color: c.surfaceVariant,
            borderRadius: BorderRadius.circular(AppRadii.full),
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child:
                    Icon(Icons.search_rounded, size: 22, color: c.textTertiary),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                // Подсказка исчезает при вводе — имя поля для TalkBack.
                child: MergeSemantics(
                  child: Semantics(
                    label: hintText,
                    child: TextField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      // ID < 9 цифр, INN — 9, ПИНФЛ — 14.
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(14),
                      ],
                      textInputAction: TextInputAction.search,
                      onChanged: onChanged,
                      onSubmitted: onSubmitted,
                      cursorColor: c.accent,
                      style: fieldStyle.copyWith(
                        color: c.textPrimary,
                        fontFeatures: _tabular,
                      ),
                      decoration: InputDecoration(
                        hintText: hintText,
                        hintStyle: fieldStyle.copyWith(color: c.textTertiary),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        onPressed: onClear,
                        tooltip: "Tozalaş",
                        icon: Icon(Icons.cancel_rounded,
                            size: 20, color: c.textTertiary),
                      ),
              ),
              // Видимый круг 44 = капсула 52 − 2×4 (отступ как у бегунка
              // сегмента), зона нажатия 48. Повторное нажатие во время
              // запроса VM игнорирует сама.
              IconButton.filled(
                onPressed: onSearch,
                tooltip: "Qidiriş",
                style: IconButton.styleFrom(
                  backgroundColor: c.accentFill,
                  foregroundColor: c.onAccent,
                  minimumSize: const Size.square(44),
                  fixedSize: const Size.square(44),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                icon: AnimatedSwitcher(
                  duration: AppMotion.of(context, AppMotion.fast),
                  child: isSearching
                      ? SizedBox.square(
                          key: const ValueKey('busy'),
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: c.onAccent,
                          ),
                        )
                      : const Icon(Icons.arrow_forward_rounded,
                          key: ValueKey('go'), size: 20),
                ),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: AppMotion.of(context, AppMotion.normal),
          curve: AppMotion.easeOut,
          child: errorText == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(
                      left: AppSpacing.md, top: AppSpacing.sm),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      errorText!,
                      style: AppTypography.secondary(context)
                          .copyWith(color: c.error),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

// ─── Motion ───────────────────────────────────────────────

/// Появление строки: fade + подъём на 8 dp, 10 мс между строками,
/// анимируются только первые 5 — весь каскад укладывается в 300 мс.
class FarmerStagger extends StatefulWidget {
  final int index;
  final Widget child;

  const FarmerStagger({super.key, required this.index, required this.child});

  @override
  State<FarmerStagger> createState() => _FarmerStaggerState();
}

class _FarmerStaggerState extends State<FarmerStagger>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: AppMotion.normal,
  );
  Timer? _timer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Ленивый список пересоздаёт карточки при прокрутке назад к началу —
    // проявляем только то, что построено на непрокрученном экране.
    final pos = Scrollable.maybeOf(context)?.position;
    final scrolled = pos != null && pos.hasPixels && pos.pixels > 0;
    if (widget.index >= 5 || scrolled || farmerReduceMotion(context)) {
      _c.value = 1;
    } else {
      _timer = Timer(Duration(milliseconds: 10 * widget.index), _c.forward);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = CurvedAnimation(parent: _c, curve: AppMotion.easeOut);
    return AnimatedBuilder(
      animation: t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: t.value,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - t.value)),
          child: child,
        ),
      ),
    );
  }
}

/// Нажатие: сжатие до 0.97, без ряби; без анимаций — притухание.
/// [semanticLabel] — только то, чего нет в текстах карточки: они и так
/// зачитываются. [tapHint] — что сделает нажатие («Double tap to …»).
class FarmerPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final String? tapHint;

  const FarmerPressable({
    super.key,
    required this.child,
    this.onTap,
    this.semanticLabel,
    this.tapHint,
  });

  @override
  State<FarmerPressable> createState() => _FarmerPressableState();
}

class _FarmerPressableState extends State<FarmerPressable> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap != null && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = farmerReduceMotion(context);
    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      onTapHint: widget.onTap == null ? null : widget.tapHint,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: reduce
            ? Opacity(opacity: _down ? 0.6 : 1, child: widget.child)
            : AnimatedScale(
                scale: _down ? 0.97 : 1,
                duration: _down ? AppMotion.instant : AppMotion.normal,
                curve: AppMotion.easeOut,
                child: widget.child,
              ),
      ),
    );
  }
}

/// Число, которое «докатывается» до нового значения (250 мс). При первом
/// показе стоит на месте — катится только при изменении.
class FarmerRollingNumber extends StatelessWidget {
  final double value;
  final String Function(double v) format;
  final TextStyle style;
  final int? maxLines;

  const FarmerRollingNumber({
    super.key,
    required this.value,
    required this.format,
    required this.style,
    this.maxLines = 1,
  });

  static String integer(double v) => farmerInt(v);
  static String hectares(double v) => farmerHectares(v);

  @override
  Widget build(BuildContext context) {
    final s = style.copyWith(fontFeatures: _tabular);
    if (farmerReduceMotion(context)) {
      return Text(format(value), style: s, maxLines: maxLines);
    }
    // begin учитывается только при первом построении.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: value, end: value),
      duration: AppMotion.normal,
      curve: AppMotion.easeOut,
      builder: (context, v, _) => Text(
        format(v),
        style: s,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        semanticsLabel: format(value),
      ),
    );
  }
}

/// Полоса, растущая слева направо до [fraction] (0…1).
class FarmerGrowBar extends StatelessWidget {
  final double fraction;
  final Color color;
  final double height;

  const FarmerGrowBar({
    super.key,
    required this.fraction,
    required this.color,
    this.height = 6,
  });

  @override
  Widget build(BuildContext context) {
    final target = fraction.clamp(0.0, 1.0);
    // Дорожка switchTrack заметна и на белой карточке; число рядом
    // дублирует полосу текстом.
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height.r,
        color: context.colors.switchTrack,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: target, end: target),
          duration: AppMotion.of(context, AppMotion.normal),
          curve: AppMotion.easeOut,
          builder: (context, v, _) => FractionallySizedBox(
            widthFactor: v,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(height),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Горизонтальная затухающая тряска (≈6 dp, 3 качания, 300 мс) — срабатывает, когда
/// [trigger] меняется и [active] == true.
class FarmerShake extends StatefulWidget {
  final int trigger;
  final bool active;
  final Widget child;

  const FarmerShake({
    super.key,
    required this.trigger,
    required this.child,
    this.active = true,
  });

  @override
  State<FarmerShake> createState() => _FarmerShakeState();
}

class _FarmerShakeState extends State<FarmerShake>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: AppMotion.page,
  );

  @override
  void didUpdateWidget(covariant FarmerShake old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger &&
        widget.active &&
        !farmerReduceMotion(context)) {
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
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value;
        final dx =
            t == 0 || t == 1 ? 0.0 : 6 * math.sin(t * math.pi * 6) * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
    );
  }
}

/// Плоский плейсхолдер строки, пока грузится список.
class FarmerSkeletonBlock extends StatelessWidget {
  final double width;
  final double height;
  final bool tinted;

  const FarmerSkeletonBlock({
    super.key,
    required this.width,
    this.height = 14,
    this.tinted = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: width.r,
      height: height.r,
      decoration: BoxDecoration(
        color: tinted ? c.tintWash : farmerInnerFill(context),
        borderRadius: BorderRadius.circular(6.r),
      ),
    );
  }
}

/// Заголовок секции над блоком: 14 semibold, textSecondary, без капса.
class FarmerSectionHeader extends StatelessWidget {
  final String text;
  final Widget? trailing;

  const FarmerSectionHeader(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4.r, 0, 4.r, 8.r),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                text,
                style: AppTypography.secondary(context).copyWith(
                  fontWeight: FontWeight.w600,
                  color: context.colors.textSecondary,
                ),
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Строка под списком, если следующая страница не загрузилась.
class FarmerLoadMoreError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const FarmerLoadMoreError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTypography.secondary(context)
                .copyWith(color: context.colors.textSecondary),
          ),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text(AppStrings.buttonTryAgain),
          ),
        ],
      ),
    );
  }
}
