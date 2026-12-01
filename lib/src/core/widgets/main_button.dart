import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import '../../../design_system/tokens/radii.dart';
import '../../../design_system/tokens/spacing.dart';
import '../../../design_system/tokens/typography.dart';
import '../../../localization/app_strings.dart';

/// Главная кнопка экрана: зелёная капсула 52 dp во всю ширину.
/// Нижний отступ не добавляет — его задаёт экран (SafeArea и т.п.).
class MainButton extends StatefulWidget {
  final String text;
  final bool? isLoading;
  final VoidCallback onTap;
  final bool isEnabled;

  const MainButton({
    super.key,
    required this.text,
    required this.onTap,
    this.isLoading,
    this.isEnabled = true,
  });

  @override
  State<MainButton> createState() => _MainButtonState();
}

class _MainButtonState extends State<MainButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scale =
      AnimationController.unbounded(vsync: this, value: 1);
  bool _pressed = false;

  bool get _loading => widget.isLoading == true;
  bool get _active => widget.isEnabled && !_loading;

  // Под пальцем кнопка подрастает (Glisse); пружина без перелёта.
  void _press(bool down) {
    if (_pressed == down) return;
    setState(() => _pressed = down);
    if (MediaQuery.disableAnimationsOf(context)) return;
    _scale.animateWith(SpringSimulation(
        AppMotion.tabSlide, _scale.value, down ? 1.04 : 1, _scale.velocity));
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Нажатие — заливка + 15 % чёрного: сразу, обратно за 200 мс.
    final fill =
        _pressed ? Color.lerp(c.accentFill, Colors.black, 0.15)! : c.accentFill;

    return Semantics(
      button: true,
      enabled: _active,
      label: widget.text,
      // Иначе TalkBack скажет только «недоступно», без признака запроса.
      value: _loading ? AppStrings.loading : null,
      onTap: _active ? widget.onTap : null,
      excludeSemantics: true,
      child: GestureDetector(
        excludeFromSemantics: true,
        onTapDown: _active ? (_) => _press(true) : null,
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: _active ? widget.onTap : null,
        child: Opacity(
          opacity: widget.isEnabled ? 1 : 0.35,
          child: ScaleTransition(
            scale: _scale,
            child: AnimatedContainer(
              duration: _pressed
                  ? Duration.zero
                  : AppMotion.of(context, const Duration(milliseconds: 200)),
              curve: AppMotion.easeOut,
              width: double.infinity,
              height: 52,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.buttonPaddingHorizontal),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(AppRadii.button),
              ),
              child: _loading
                  ? SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: c.onAccent,
                      ),
                    )
                  : Text(
                      widget.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          AppTypography.button(context).copyWith(color: c.onAccent),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
