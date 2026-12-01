import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:agro_employee_public/design_system/components/field_error.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

import 'package:agro_employee_public/localization/app_strings.dart';

import 'farmer_ui.dart';

/// Inset-grouped блок полей: одна плоская карточка, строки разделены
/// тонкой линией от начала текста.
class FarmerFormGroup extends StatelessWidget {
  final List<Widget> children;

  const FarmerFormGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(Divider(
          height: 0.5,
          thickness: 0.5,
          indent: AppSpacing.cardPadding,
          color: context.colors.cardDivider,
        ));
      }
      rows.add(children[i]);
    }
    return Container(
      decoration: farmerCardDecoration(context),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: rows),
    );
  }
}

/// Поле без рамки: подпись сверху, ввод, ошибка выезжает снизу и поле
/// трясётся, когда [shakeTrigger] меняется при наличии ошибки.
/// [helperText] — нейтральная подсказка на месте ошибки.
class FarmerFormField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hintText;
  final String? errorText;
  final String? helperText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final bool readOnly;
  final Widget? trailing;
  final TextInputAction textInputAction;
  final int shakeTrigger;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final int maxLines;

  /// «*» после подписи, как в формах плантации; TalkBack — «majburiy».
  final bool required;

  /// Фокус ушёл с поля.
  final VoidCallback? onBlur;

  const FarmerFormField({
    super.key,
    required this.label,
    required this.controller,
    required this.shakeTrigger,
    this.hintText,
    this.errorText,
    this.keyboardType,
    this.inputFormatters,
    this.maxLength,
    this.readOnly = false,
    this.trailing,
    this.textInputAction = TextInputAction.next,
    this.helperText,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.maxLines = 1,
    this.onBlur,
    this.required = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasError = errorText != null;
    final message = errorText ?? helperText;
    final fieldStyle = AppTypography.bodyLarge(context);
    // Табличные цифры — только числовым полям: в тексте tnum раздувает дефис.
    final tabular = keyboardType?.index == TextInputType.number.index ||
        keyboardType?.index == TextInputType.phone.index;
    // Подпись, поле и ошибка — один узел для TalkBack («INN, поле ввода…»);
    // кнопка справа остаётся отдельной.
    final field = MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedDefaultTextStyle(
            duration: AppMotion.of(context, AppMotion.fast),
            style: AppTypography.secondary(context).copyWith(
              fontWeight: FontWeight.w500,
              color: hasError ? c.error : c.textSecondary,
            ),
            child: Text.rich(
              TextSpan(text: label, children: [
                if (required)
                  TextSpan(text: ' *', style: TextStyle(color: c.error)),
              ]),
              semanticsLabel:
                  required ? '$label, ${AppStrings.requiredSuffix}' : null,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onFocusChange: (focused) {
              if (!focused) onBlur?.call();
            },
            child: TextField(
              controller: controller,
              keyboardType: keyboardType ?? TextInputType.text,
              inputFormatters: inputFormatters,
              maxLength: maxLength,
              readOnly: readOnly,
              textInputAction: textInputAction,
              textCapitalization: textCapitalization,
              autofillHints: readOnly ? null : autofillHints,
              minLines: 1,
              maxLines: maxLines,
              cursorColor: c.accent,
              style: fieldStyle.copyWith(
                color: readOnly ? c.textSecondary : c.textPrimary,
                fontFeatures:
                    tabular ? const [FontFeature.tabularFigures()] : null,
              ),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: fieldStyle.copyWith(color: c.textTertiary),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                isDense: true,
                counterText: '',
                contentPadding:
                    const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              ),
            ),
          ),
          AnimatedSize(
            duration: AppMotion.of(context, AppMotion.normal),
            curve: AppMotion.easeOut,
            alignment: Alignment.topLeft,
            child: AnimatedSwitcher(
              duration: AppMotion.of(context, AppMotion.fast),
              child: message != null
                  ? Padding(
                      key: ValueKey(message),
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      // TalkBack зачитывает появившуюся ошибку сам.
                      child: Semantics(
                        liveRegion: true,
                        // Ошибка — общим видом полей форм (caption, error).
                        child: Text(
                          message,
                          style: hasError
                              ? fieldErrorStyle(context)
                              : AppTypography.caption(context)
                                  .copyWith(color: c.textSecondary),
                        ),
                      ),
                    )
                  : const SizedBox(
                      key: ValueKey('none'), width: double.infinity),
            ),
          ),
        ],
      ),
    );
    return FarmerShake(
      trigger: shakeTrigger,
      active: hasError,
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppSpacing.cardPadding, 12.r,
            trailing == null ? AppSpacing.cardPadding : 8.r, 12.r),
        child: trailing == null
            ? field
            : Row(
                // Кнопка — напротив ввода, ошибка снизу её не сдвигает.
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: field),
                  const SizedBox(width: AppSpacing.sm),
                  Padding(
                    padding: EdgeInsets.only(
                        top: _trailingTop(context, fieldStyle)),
                    child: trailing!,
                  ),
                ],
              ),
      ),
    );
  }

  /// Отступ, при котором кнопка по центру строки ввода (подпись + xs сверху).
  static double _trailingTop(BuildContext context, TextStyle fieldStyle) {
    final scaler = MediaQuery.textScalerOf(context);
    double line(TextStyle s) => scaler.scale(s.fontSize!) * (s.height ?? 1);
    final inputCenter = line(AppTypography.secondary(context)) +
        AppSpacing.xs +
        (line(fieldStyle) + 2 * AppSpacing.xs) / 2;
    return math.max(0, inputCenter - AppSpacing.minTouchTarget / 2);
  }
}

/// Круглая кнопка «найти / обновить по INN» внутри строки INN.
class FarmerLookupButton extends StatelessWidget {
  final bool isLoading;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const FarmerLookupButton({
    super.key,
    required this.isLoading,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final accent = context.colors.accent;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: !isLoading,
        label: tooltip,
        child: SizedBox.square(
          dimension: AppSpacing.minTouchTarget,
          child: Material(
            color: farmerInnerFill(context),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: isLoading ? null : onPressed,
              child: Center(
                child: AnimatedSwitcher(
                  duration: AppMotion.of(context, AppMotion.fast),
                  child: isLoading
                      ? SizedBox.square(
                          key: const ValueKey('busy'),
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: accent,
                          ),
                        )
                      : Icon(icon,
                          key: const ValueKey('icon'), size: 20, color: accent),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Нижняя панель формы с кнопкой сохранения (над системной навигацией).
class FarmerSaveBar extends StatelessWidget {
  final Widget child;

  const FarmerSaveBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: AppSpacing.ms),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding, AppSpacing.sm,
            AppSpacing.screenPadding, 0),
        child: child,
      ),
    );
  }
}

/// Спрашивает, уходить ли с формы с несохранёнными изменениями.
Future<bool> confirmDiscardFarmerChanges(BuildContext context) async {
  final leave = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text("Özgarişlar saqlanmagan"),
      content: const Text("Çiqsangiz, kiritilgan maʼlumotlar yöqoladi."),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text("Qoliş"),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style:
              TextButton.styleFrom(foregroundColor: context.colors.destructive),
          child: const Text("Çiqiş"),
        ),
      ],
    ),
  );
  return leave ?? false;
}

/// Ключи полей формы, чтобы после неудачной отправки докрутить экран до
/// первого поля с ошибкой.
mixin FarmerFormReveal<T extends StatefulWidget> on State<T> {
  final _fieldKeys = <TextEditingController, GlobalKey>{};

  GlobalKey fieldKey(TextEditingController c) =>
      _fieldKeys.putIfAbsent(c, GlobalKey.new);

  void revealField(TextEditingController? c) {
    final target = c == null ? null : _fieldKeys[c]?.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: 0.1,
      duration: AppMotion.of(context, AppMotion.normal),
      curve: AppMotion.easeOut,
    );
  }
}
