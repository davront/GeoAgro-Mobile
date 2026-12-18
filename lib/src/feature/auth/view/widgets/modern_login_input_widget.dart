import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

/// Поле входа без рамки — живёт внутри общего grouped-блока на экране
/// логина. Подпись поля плавает над вводом.
class ModernLoginInputWidget extends StatefulWidget {
  final String label;
  final IconData? icon;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final bool obscureText;
  final TextInputAction? textInputAction;
  final FocusNode? focusNode;
  final VoidCallback? onSubmitted;
  final Iterable<String>? autofillHints;

  const ModernLoginInputWidget({
    super.key,
    required this.label,
    this.icon,
    required this.controller,
    this.validator,
    this.obscureText = false,
    this.textInputAction,
    this.focusNode,
    this.onSubmitted,
    this.autofillHints,
  });

  @override
  State<ModernLoginInputWidget> createState() => _ModernLoginInputWidgetState();
}

class _ModernLoginInputWidgetState extends State<ModernLoginInputWidget> {
  late bool _obscureText = widget.obscureText;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final input = AppTypography.input(context);
    final hasIcon = widget.icon != null;
    // При ошибке подпись и иконка красные, как подпись в FarmerFormField.
    Color tone(Set<WidgetState> s) =>
        s.contains(WidgetState.error) ? c.error : c.textTertiary;
    // Нижний отступ: ошибка под последним полем не прижата к краю блока.
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: TextFormField(
        controller: widget.controller,
        focusNode: widget.focusNode,
        obscureText: widget.obscureText && _obscureText,
        // Логин и пароль: без автозамены и подсказок клавиатуры.
        autocorrect: false,
        enableSuggestions: false,
        autofillHints: widget.autofillHints,
        // 150 — предел username в Django; пароль тоже не длиннее.
        inputFormatters: [LengthLimitingTextInputFormatter(150)],
        textInputAction: widget.textInputAction ?? TextInputAction.next,
        onFieldSubmitted: (_) => widget.onSubmitted?.call(),
        validator: widget.validator,
        style: input.copyWith(color: c.textPrimary),
        cursorColor: c.accent,
        decoration: InputDecoration(
          labelText: widget.label,
          labelStyle: WidgetStateTextStyle.resolveWith(
              (s) => input.copyWith(color: tone(s))),
          floatingLabelStyle: WidgetStateTextStyle.resolveWith(
              (s) => AppTypography.caption(context).copyWith(color: tone(s))),
          iconColor: WidgetStateColor.resolveWith(tone),
          errorStyle: AppTypography.caption(context).copyWith(color: c.error),
          // icon, а не prefixIcon: иконка вне поля, и ошибка начинается с
          // того же края, что ввод и подпись (56 — как отступ разделителя).
          icon: hasIcon
              ? Padding(
                  padding:
                      const EdgeInsetsDirectional.only(start: AppSpacing.md),
                  child: SizedBox(
                    width: 24,
                    child: Icon(widget.icon, size: 22),
                  ),
                )
              : null,
          contentPadding: EdgeInsetsDirectional.fromSTEB(
              hasIcon ? 0 : AppSpacing.md,
              AppSpacing.ms,
              AppSpacing.md,
              AppSpacing.ms),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          suffixIcon: widget.obscureText
              ? IconButton(
                  tooltip:
                      _obscureText ? "Parolni körsatiş" : "Parolni yaşiriş",
                  icon: Icon(
                    _obscureText
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: c.textTertiary,
                    size: 22,
                  ),
                  onPressed: () => setState(() => _obscureText = !_obscureText),
                )
              : null,
        ),
      ),
    );
  }
}
