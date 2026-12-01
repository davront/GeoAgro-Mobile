import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../tokens/adaptive_colors.dart';
import '../tokens/motion.dart';

// Glisse: стекло — blur 3 + насыщенность 1.5, материал surface — blur 22 + 1.9.
final ImageFilter _glassFilter = ImageFilter.compose(
  outer: ColorFilter.saturation(1.5),
  inner: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
);
final ImageFilter _surfaceFilter = ImageFilter.compose(
  outer: ColorFilter.saturation(1.9),
  inner: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
);

/// Liquid glass — только для слоёв, которые плавают над контентом:
/// панель вкладок, кнопки и плашки над картой. Контент под ними плоский.
/// Стекло на стекле не кладём.
///
/// Фильтр — [BackdropFilter.grouped]: страницы роутера обёрнуты в
/// [BackdropGroup], и соседние стёкла одного экрана размываются за один
/// проход. Перекрывающиеся стёкла в один экран не кладём.
class GlassSurface extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;

  /// Заливка вместо стандартной (например, нажатое стекло).
  final Color? color;

  final bool _surface;

  /// Маленькая плашка (легенда, площадь): тень стекла `0 1 3` вместо
  /// `0 12 40` — у короткой плашки широкая тень ложится серой полосой.
  final bool compact;

  const GlassSurface({
    super.key,
    required this.child,
    required this.borderRadius,
    this.padding,
    this.color,
  })  : _surface = false,
        compact = true;

  /// Материал шторок, меню и плавающих панелей (Glisse --lg-surface):
  /// плотнее стекла, текст на нём читается над любой картой.
  const GlassSurface.surface({
    super.key,
    required this.child,
    required this.borderRadius,
    this.padding,
    this.color,
    this.compact = false,
  }) : _surface = true;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: !compact
            ? c.floatingShadows
            : [
                BoxShadow(
                  color: c.glassShadow,
                  blurRadius: 3,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter.grouped(
          filter: _surface ? _surfaceFilter : _glassFilter,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color ?? (_surface ? c.floatingSurface : c.glassFill),
              borderRadius: borderRadius,
              border: Border.all(
                color: _surface ? c.floatingEdge : c.glassEdge,
                width: 0.5,
              ),
            ),
            child: Padding(
              padding: padding ?? EdgeInsets.zero,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Круглая стеклянная кнопка над картой: видимая [size] (40), иконка —
/// половина, зона нажатия не меньше 48. Под пальцем стекло темнеет и
/// растёт на 15 px по Glisse (пружины pressIn / pressOut).
class GlassIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final Color? color;

  /// Видимый диаметр, dp. По умолчанию 40.
  final double? size;

  /// Вместо иконки — спиннер (например, пока ищем GPS).
  final bool loading;

  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.color,
    this.size,
    this.loading = false,
  });

  @override
  State<GlassIconButton> createState() => _GlassIconButtonState();
}

class _GlassIconButtonState extends State<GlassIconButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scale =
      AnimationController.unbounded(vsync: this, value: 1);
  bool _pressed = false;

  double get _size => widget.size ?? 40;
  bool get _enabled => widget.onPressed != null && !widget.loading;

  void _press(bool down) {
    if (_pressed == down) return;
    setState(() => _pressed = down);
    if (MediaQuery.disableAnimationsOf(context)) return;
    _scale.animateWith(SpringSimulation(
      down ? AppMotion.pressIn : AppMotion.pressOut,
      _scale.value,
      down ? 1 + 15 / _size : 1,
      _scale.velocity,
    ));
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size = _size;
    final glass = TweenAnimationBuilder<Color?>(
      // Загорается сразу, гаснет за 200 мс (Glisse).
      tween: ColorTween(end: _pressed ? c.glassActive : c.glassFill),
      duration: _pressed
          ? Duration.zero
          : AppMotion.of(context, const Duration(milliseconds: 200)),
      builder: (context, fill, child) => GlassSurface(
        borderRadius: BorderRadius.circular(size / 2),
        color: fill,
        child: child!,
      ),
      child: SizedBox.square(
        dimension: size,
        child: AnimatedSwitcher(
          duration: AppMotion.of(context, AppMotion.normal),
          child: widget.loading
              ? Center(
                  key: const ValueKey('loading'),
                  child: SizedBox.square(
                    dimension: size * 0.4,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.accent,
                    ),
                  ),
                )
              : Icon(
                  widget.icon,
                  key: const ValueKey('icon'),
                  size: size / 2,
                  color: widget.color ?? c.textPrimary,
                ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: _enabled,
      child: Tooltip(
        message: widget.tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _enabled ? (_) => _press(true) : null,
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onTap: _enabled ? widget.onPressed : null,
          child: SizedBox.square(
            dimension: math.max(size, 48),
            child: Center(
              child: Opacity(
                opacity: widget.onPressed == null ? 0.35 : 1,
                child: ScaleTransition(scale: _scale, child: glass),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Плавающая стеклянная капсула вкладок с «каплей» под активной вкладкой.
/// Берёт icon / selectedIcon / label из [NavigationDestination], чтобы
/// бейджи и иконки описывались там же, где раньше.
///
/// Размеры по Glisse: панель 60 (вкладка 52 + отступ 4), иконка 26,
/// подпись 10 w500. Капля переезжает пружиной tabSlide (ζ≈0,92 —
/// перелёт меньше 0,1 %, глазом не виден).
///
/// Линза Glisse: удержание 150 мс или сдвиг по горизонтали больше 4 px
/// поднимают каплю линзой (+24×16 px, тень), она едет за пальцем, а на
/// отпускании садится на ближайшую вкладку и выбирает её.
class GlassTabBar extends StatefulWidget {
  final List<NavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const GlassTabBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<GlassTabBar>
    with TickerProviderStateMixin {
  static const double _tabHeight = 52;
  static const double _inset = 4;

  /// Положение капли/линзы в вкладках (0 — первая).
  late final AnimationController _x = AnimationController.unbounded(
    vsync: this,
    value: widget.selectedIndex.toDouble(),
  );

  /// Подъём линзы: 0 — лежит каплей, 1 — поднята.
  late final AnimationController _lift =
      AnimationController.unbounded(vsync: this);

  /// Вкладка под пальцем и последняя нажатая (подсветка гаснет на ней).
  int? _pressed;
  int _lastPressed = 0;

  /// Линза поднята пальцем; [_aim] — куда её ведёт палец (во вкладках),
  /// [_under] — вкладка там же (для вибрации).
  bool _held = false;
  double _aim = 0;
  int _under = 0;

  /// Где палец лёг на панель: сдвиг считаем от этой точки.
  Offset _downAt = Offset.zero;
  Offset _lastAt = Offset.zero;

  /// Пружина, за которой линза едет, пока палец на панели.
  _FollowSpring? _follower;

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  @override
  void didUpdateWidget(GlassTabBar old) {
    super.didUpdateWidget(old);
    if (old.selectedIndex == widget.selectedIndex || _held) return;
    _settle(widget.selectedIndex);
  }

  void _settle(int i) {
    final to = i.toDouble();
    if (_reduceMotion) {
      _x.value = to;
    } else {
      _x.animateWith(
          SpringSimulation(AppMotion.tabSlide, _x.value, to, _x.velocity));
    }
  }

  void _animateLift(double to) {
    if (_reduceMotion) {
      _lift.value = 0;
    } else {
      _lift.animateWith(SpringSimulation(
          to > 0 ? AppMotion.lensLiftDrag : AppMotion.lensLiftRest,
          _lift.value,
          to,
          _lift.velocity));
    }
  }

  /// Удержание или сдвиг: линза поднимается и встаёт под палец.
  void _hold(double px, double slot) {
    _under = _targetFor(px, slot).round();
    _follower = null;
    setState(() => _held = true);
    _animateLift(1);
    _follow(px, slot);
  }

  /// Линза — по центру под пальцем, в пределах панели. Без анимаций
  /// капля сразу встаёт на вкладку под пальцем.
  double _targetFor(double px, double slot) {
    final last = widget.destinations.length - 1;
    return _reduceMotion
        ? (px / slot).floor().clamp(0, last).toDouble()
        : ((px - slot / 2) / slot).clamp(0.0, last.toDouble());
  }

  void _follow(double px, double slot) {
    if (!_held) return;
    final to = _aim = _targetFor(px, slot);
    if (to.round() != _under) {
      _under = to.round();
      HapticFeedback.selectionClick();
    }
    final f = _follower;
    if (_reduceMotion) {
      _x.value = to;
    } else if (f != null) {
      f.target = to;
    } else {
      _x.animateWith(
          _follower = _FollowSpring(AppMotion.drag, _x.value, _x.velocity, to));
    }
  }

  /// Отпускание, отмена жеста: линза садится на вкладку, ближайшую к
  /// пальцу (как в Glisse — не к отстающей линзе).
  void _release() {
    if (!_held) return;
    _follower = null;
    setState(() => _held = false);
    _animateLift(0);
    final target = _aim.round();
    _settle(target);
    // Медленный тап по выбранной вкладке — тоже выбор (как обычный тап).
    final same = target == widget.selectedIndex;
    widget.onSelected(target);
    if (same) return;
    // Родитель не принял выбор — капля возвращается на прежнюю вкладку.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.selectedIndex != target) {
        _settle(widget.selectedIndex);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _x.dispose();
    _lift.dispose();
    super.dispose();
  }

  void _setPressed(int? i) {
    if (_pressed == i) return;
    setState(() {
      _pressed = i;
      if (i != null) _lastPressed = i;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final count = widget.destinations.length;
    const radius = BorderRadius.all(Radius.circular(_tabHeight / 2));
    final lensFill = c.lensFill;
    final lensDrop = c.lensDrop;
    final motion = Listenable.merge([_x, _lift]);

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        // Вкладки лежат поверх стекла, а не внутри него: поднятая линза
        // выходит за край панели и не должна обрезаться.
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Positioned.fill(
              child: GlassSurface(
                borderRadius:
                    BorderRadius.all(Radius.circular(_tabHeight / 2 + _inset)),
                child: SizedBox.expand(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(_inset),
              child: SizedBox(
                height: _tabHeight,
                child: LayoutBuilder(builder: (context, box) {
                  final w = box.maxWidth / count;
                  return RawGestureDetector(
                    // У вкладок своя семантика; действия панели не нужны.
                    excludeFromSemantics: true,
                    // Только горизонтальный сдвиг и удержание: вертикальный
                    // жест панель не забирает.
                    gestures: {
                      HorizontalDragGestureRecognizer:
                          GestureRecognizerFactoryWithHandlers<
                              HorizontalDragGestureRecognizer>(
                        HorizontalDragGestureRecognizer.new,
                        (r) => r
                          ..gestureSettings =
                              const DeviceGestureSettings(touchSlop: 4)
                          ..onDown = ((d) => _downAt = _lastAt = d.localPosition)
                          // Почти вертикальный свайп линзу не поднимает.
                          ..onStart = ((d) {
                            _lastAt = d.localPosition;
                            final m = d.localPosition - _downAt;
                            if (m.dx.abs() > m.dy.abs()) {
                              _hold(d.localPosition.dx, w);
                            }
                          })
                          ..onUpdate = ((d) {
                            _lastAt = d.localPosition;
                            _follow(d.localPosition.dx, w);
                          })
                          ..onEnd = ((_) {
                            if (_held) {
                              _release();
                            } else if ((_lastAt - _downAt).distance <
                                kTouchSlop) {
                              // Дрожание пальца: drag (slop 4) забрал арену
                              // у тапа, но это тап — вкладка под пальцем.
                              widget.onSelected(
                                  (_downAt.dx / w).floor().clamp(0, count - 1));
                            }
                          })
                          ..onCancel = _release,
                      ),
                      LongPressGestureRecognizer:
                          GestureRecognizerFactoryWithHandlers<
                              LongPressGestureRecognizer>(
                        () => LongPressGestureRecognizer(
                            duration: const Duration(milliseconds: 150)),
                        (r) => r
                          ..onLongPressStart =
                              ((d) => _hold(d.localPosition.dx, w))
                          ..onLongPressMoveUpdate =
                              ((d) => _follow(d.localPosition.dx, w))
                          ..onLongPressEnd = ((_) => _release())
                          ..onLongPressCancel = _release,
                      ),
                    },
                    child: AnimatedBuilder(
                      animation: motion,
                      builder: (context, _) {
                        final x = _x.value.clamp(0.0, count - 1.0);
                        final l = _lift.value.clamp(0.0, 1.0);
                        final sy = 1 + 16 / _tabHeight * l;
                        Widget slot(Widget child) => Positioned(
                              left: w * x,
                              top: 0,
                              bottom: 0,
                              width: w,
                              child: Transform.scale(
                                scaleX: 1 + 24 / w * l,
                                scaleY: sy,
                                child: child,
                              ),
                            );
                        final lensOpacity = math.min(1.0, l * 1.6);
                        final tinted = _held ? x.round() : widget.selectedIndex;
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Капля гаснет, пока линза поднимается.
                            slot(DecoratedBox(
                              decoration: BoxDecoration(
                                color: c.glassDrop.withValues(
                                    alpha:
                                        c.glassDrop.a * math.max(0, 1 - l * 2)),
                                borderRadius: radius,
                              ),
                            )),
                            if (l > 0)
                              slot(DecoratedBox(
                                decoration: BoxDecoration(
                                  color: lensFill.withValues(
                                      alpha: lensFill.a * lensOpacity),
                                  borderRadius: radius,
                                  // Блик-обводка.
                                  border: Border.all(
                                    color: Colors.white
                                        .withValues(alpha: 0.45 * lensOpacity),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: lensDrop.withValues(
                                          alpha: lensDrop.a * l),
                                      offset: Offset(0, 7 / sy),
                                      blurRadius: 11 / sy,
                                    ),
                                  ],
                                ),
                              )),
                            // Отклик нажатия: подсветка сразу, гаснет за 140 мс.
                            Positioned(
                              left: w * _lastPressed,
                              top: 0,
                              bottom: 0,
                              width: w,
                              child: AnimatedOpacity(
                                opacity: _pressed != null ? 1 : 0,
                                duration: _pressed != null
                                    ? Duration.zero
                                    : AppMotion.of(context,
                                        const Duration(milliseconds: 140)),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                      color: c.glassDrop, borderRadius: radius),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                for (var i = 0; i < count; i++)
                                  Expanded(
                                    child: _GlassTab(
                                      destination: widget.destinations[i],
                                      selected: i == widget.selectedIndex,
                                      tinted: i == tinted,
                                      onPressed: (down) =>
                                          _setPressed(down ? i : null),
                                      onTap: () {
                                        if (i != widget.selectedIndex) {
                                          HapticFeedback.selectionClick();
                                        }
                                        widget.onSelected(i);
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Пружина с подвижной целью (как в демо Glisse). Пересоздавать
/// [SpringSimulation] на каждое движение пальца нельзя: тикер начинает
/// новую симуляцию с нуля, и линза стоит на месте, пока палец едет.
class _FollowSpring extends Simulation {
  final SpringDescription spring;
  double target;
  double _x;
  double _v;
  double _t = 0;

  _FollowSpring(this.spring, this._x, this._v, this.target);

  @override
  double x(double time) {
    // Полуявный Эйлер шагами по 1 мс; время у контроллера только растёт.
    while (_t < time) {
      final h = math.min(0.001, time - _t);
      _v += (-spring.stiffness * (_x - target) - spring.damping * _v) /
          spring.mass *
          h;
      _x += _v * h;
      _t += h;
    }
    return _x;
  }

  @override
  double dx(double time) {
    x(time);
    return _v;
  }

  /// Не останавливается, пока палец держит линзу.
  @override
  bool isDone(double time) => false;
}

class _GlassTab extends StatelessWidget {
  final NavigationDestination destination;
  final bool selected;

  /// Цвет выбранной: сама выбранная или вкладка под поднятой линзой.
  final bool tinted;
  final ValueChanged<bool> onPressed;
  final VoidCallback onTap;

  const _GlassTab({
    required this.destination,
    required this.selected,
    required this.tinted,
    required this.onPressed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = tinted ? c.tabSelected : c.textPrimary;
    // Merge: текст бейджа в иконке (счётчик задач) попадает в узел
    // вкладки — «Vazifalar 3». Подпись исключена: она уже в label.
    return MergeSemantics(
      child: Semantics(
        container: true,
        selected: selected,
        button: true,
        label: destination.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => onPressed(true),
          onTapUp: (_) => onPressed(false),
          onTapCancel: () => onPressed(false),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconTheme(
                data: IconThemeData(size: 26, color: color),
                child: tinted
                    ? (destination.selectedIcon ?? destination.icon)
                    : destination.icon,
              ),
              const SizedBox(height: 1),
              // Подпись растёт не больше ×1,1 и ужимается до ширины капли
              // с полями 6 dp (между соседними ≥12 dp): на ts 1,3 подписи
              // «Fermerlar» и «Statistika» не слипаются.
              ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.1,
                      child: Text(
                        destination.label,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 10,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                          color: color,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
