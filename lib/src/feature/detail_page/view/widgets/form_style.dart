import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit, SemanticsService;
import 'package:flutter/services.dart';

import 'package:agro_employee_public/design_system/components/field_error.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:agro_employee_public/src/feature/edit/vm/edit_input_rules.dart';

export 'package:agro_employee_public/design_system/components/field_error.dart'
    show FormErrorText, fieldErrorStyle;

/// Общий визуальный язык форм плантации (создание, редактирование, шторки):
/// inset-grouped блоки `surfaceVariant` на `background`, поля без рамок
/// с заливкой, которая видна и на карточке, и в шторке.

/// Заливка поля внутри карточки/шторки.
Color formFieldFill(BuildContext context) => context.colors.fieldFill;

Duration formMotion(BuildContext context, [int ms = 300]) =>
    AppMotion.of(context, Duration(milliseconds: ms));

InputDecoration formInputDecoration(
  BuildContext context, {
  String? hintText,
  bool hasError = false,
  String? errorText,
  String? suffixText,
  bool hideCounter = false,
}) {
  final c = context.colors;
  final radius = BorderRadius.circular(AppRadii.input);
  final error = hasError || errorText != null;
  return InputDecoration(
    hintText: hintText,
    // Ошибка — с левого края подписи поля, как во всех формах, а не с
    // отступа текста (декоратор ставит её на contentPadding.start + зазор
    // OutlineInputBorder 4; ширина ей отдана полная, поэтому сдвиг влево
    // ничего не обрезает).
    error: errorText == null
        ? null
        : Transform.translate(
            offset: const Offset(-(AppSpacing.inputPaddingHorizontal + 4), 0),
            child:
                Text(errorText, maxLines: 3, style: fieldErrorStyle(context)),
          ),
    filled: true,
    fillColor: formFieldFill(context),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.inputPaddingHorizontal,
      vertical: 14,
    ),
    counterText: hideCounter ? "" : null,
    // Не suffixText/suffix: их узел семантики с sortKey не сливается в
    // MergeSemantics поля (assert isMergedIntoParent). Единицу озвучивает
    // подпись поля (CustomTextFieldWithLabel).
    suffixIcon: suffixText == null
        ? null
        : Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.sm,
              end: AppSpacing.inputPaddingHorizontal,
            ),
            child: ExcludeSemantics(
              child: Text(
                suffixText,
                style: AppTypography.bodyLarge(context)
                    .copyWith(color: c.textTertiary),
              ),
            ),
          ),
    suffixIconConstraints: const BoxConstraints(),
    hintStyle: AppTypography.bodyLarge(context).copyWith(color: c.textTertiary),
    border:
        OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
    enabledBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide:
          error ? BorderSide(color: c.error, width: 1.5) : BorderSide.none,
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: c.error, width: 1.5),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: c.error, width: 2),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: error ? c.error : c.accent, width: 2),
    ),
  );
}

/// Подпись над полем внутри карточки.
class FormFieldLabel extends StatelessWidget {
  final String text;

  /// «*» после подписи; TalkBack читает «…, majburiy», а не «звёздочка».
  final bool required;
  const FormFieldLabel(this.text, {super.key, this.required = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text.rich(
        TextSpan(text: text, children: [
          if (required) TextSpan(text: ' *', style: TextStyle(color: c.error)),
        ]),
        semanticsLabel: required ? '$text, ${AppStrings.requiredSuffix}' : null,
        style: AppTypography.secondary(context).copyWith(
          fontWeight: FontWeight.w500,
          color: c.textSecondary,
        ),
      ),
    );
  }
}

/// Горизонтальное поле [FormSection] по умолчанию.
const double formSectionInset = 16;

/// Горизонтальная лента внутри [FormSection] выходит до краёв карточки:
/// обрезка при прокрутке приходится на край карточки, а не на её поле.
/// Ленте нужен свой `padding` слева на [formSectionInset].
Widget bleedToFormSectionEdges(Widget child) => LayoutBuilder(
      builder: (context, box) => OverflowBox(
        fit: OverflowBoxFit.deferToChild,
        minWidth: box.maxWidth + 2 * formSectionInset,
        maxWidth: box.maxWidth + 2 * formSectionInset,
        child: child,
      ),
    );

/// Inset-grouped секция: заголовок `textTertiary` над блоком
/// `surfaceVariant` с радиусом 24. Без рамок и теней.
class FormSection extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  const FormSection({
    super.key,
    this.title,
    required this.children,
    this.padding =
        const EdgeInsets.fromLTRB(formSectionInset, 16, formSectionInset, 4),
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) FormGroupTitle(title!),
          Container(
            width: double.infinity,
            padding: padding,
            decoration: BoxDecoration(
              color: c.surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            // Условные поля (подтипы и т.п.) появляются плавно.
            child: AnimatedSize(
              duration: formMotion(context),
              curve: AppMotion.easeOut,
              alignment: Alignment.topCenter,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Заголовок группы над карточкой (как у [FormSection]).
class FormGroupTitle extends StatelessWidget {
  final String text;
  const FormGroupTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: AppSpacing.sm),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: AppTypography.secondary(context).copyWith(
            fontWeight: FontWeight.w600,
            color: context.colors.textTertiary,
          ),
        ),
      ),
    );
  }
}

/// Верх шторки: заголовок по центру.
class SheetHeader extends StatelessWidget {
  final String title;
  const SheetHeader(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Center(
        child: Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.headlineMedium(context)
                .copyWith(color: context.colors.textPrimary),
          ),
        ),
      ),
    );
  }
}

/// Закреплённые внизу шторки кнопки «Bekor qilish» / «Qo'shish».
class SheetActions extends StatelessWidget {
  final VoidCallback onCancel;
  final VoidCallback onConfirm;
  final String confirmLabel;

  const SheetActions({
    super.key,
    required this.onCancel,
    required this.onConfirm,
    this.confirmLabel = "Qöşiş",
  });

  @override
  Widget build(BuildContext context) {
    // Линия сверху: прокрутка формы уходит под кнопки, а не обрывается о них.
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.colors.divider)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            children: [
              // Отмена — акцентный текст, как в диалогах и шторке комментария.
              Expanded(
                child: TextButton(
                  onPressed: onCancel,
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: const Text("Bekor qiliş"),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: FilledButton(
                  onPressed: onConfirm,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: Text(confirmLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Открывает шторку формы в общем стиле: радиус 28, ручка, `surfaceVariant`.
/// Высота — по содержимому, не больше 90 % экрана.
Future<T?> showFormSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.colors.surfaceVariant,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
    ),
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(
        // Минус ручка showDragHandle: иначе на 640 верх уходит под статус-бар.
        maxHeight:
            MediaQuery.sizeOf(context).height * 0.9 - kMinInteractiveDimension,
      ),
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: builder(context),
        ),
      ),
    ),
  );
}

/// Строка «добавить …» внутри формы: иконка `accent` + подпись,
/// сжимается до 0.97 при нажатии.
class FormAddRow extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  /// Боковой отступ; 0 — внутри карточки, у которой свой отступ уже есть.
  final double inset;

  const FormAddRow({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.inset = AppSpacing.md,
  });

  @override
  State<FormAddRow> createState() => _FormAddRowState();
}

class _FormAddRowState extends State<FormAddRow> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.onPressed != null && !widget.isLoading;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: () => setState(() => _down = false),
        onTap: enabled ? widget.onPressed : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: AppMotion.of(context, AppMotion.fast),
          curve: AppMotion.easeOut,
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: EdgeInsets.symmetric(horizontal: widget.inset),
            decoration: BoxDecoration(
              color: c.surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 22,
                  child: AnimatedSwitcher(
                    duration: formMotion(context, 200),
                    child: widget.isLoading
                        ? CircularProgressIndicator(
                            key: const ValueKey('l'),
                            strokeWidth: 2,
                            color: c.accent,
                          )
                        : Icon(Icons.add_circle_rounded,
                            key: const ValueKey('i'),
                            size: 22,
                            color: c.accent),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.label,
                    style: AppTypography.bodyLarge(context).copyWith(
                      fontWeight: FontWeight.w500,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Строка «подпись — значение» для списков внутри карточки. Не влезают
/// в строку (крупный шрифт, узкий экран) — значение уходит под подпись
/// целиком, а не ломается посреди слова или суммы.
class FormValueRow extends StatelessWidget {
  final String label;
  final String value;
  const FormValueRow(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        children: [
          Text(
            label,
            style: AppTypography.secondary(context)
                .copyWith(color: c.textTertiary),
          ),
          Text(
            value,
            style: AppTypography.secondary(context).copyWith(
              color: c.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Круглая кнопка удаления 48×48 для карточек списков.
class FormRemoveButton extends StatelessWidget {
  final VoidCallback onPressed;
  const FormRemoveButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: "Öçiriş",
      constraints: const BoxConstraints(
          minWidth: AppSpacing.minTouchTarget,
          minHeight: AppSpacing.minTouchTarget),
      onPressed: onPressed,
      icon: Icon(Icons.remove_circle_outline_rounded,
          size: 22, color: context.colors.destructive),
    );
  }
}

/// Список добавленных элементов (мевали худудлар, субсидии) одной
/// inset-grouped карточкой: блоки «подпись — значение», между ними
/// волосяная линия; удаление/правка — иконками справа сверху блока.
/// Вставка/удаление строк — через AnimatedSize.
class FormItemsCard extends StatelessWidget {
  final List<List<(String, String)>> items;
  final void Function(int) onRemove;
  final void Function(int)? onEdit;

  const FormItemsCard({
    super.key,
    required this.items,
    required this.onRemove,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedSize(
      duration: formMotion(context),
      curve: AppMotion.easeOut,
      alignment: Alignment.topCenter,
      child: items.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: formFieldFill(context),
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                child: Column(
                  children: [
                    for (int i = 0; i < items.length; i++) ...[
                      if (i > 0)
                        Padding(
                          padding: const EdgeInsets.only(left: 16),
                          child: Divider(
                              height: 0.5,
                              thickness: 0.5,
                              color: c.cardDivider),
                        ),
                      InkWell(
                        onTap: onEdit == null ? null : () => onEdit!(i),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 4, 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Column(
                                    children: [
                                      for (final (label, value) in items[i])
                                        FormValueRow(label, value),
                                    ],
                                  ),
                                ),
                              ),
                              Column(
                                children: [
                                  if (onEdit != null)
                                    IconButton(
                                      tooltip: "Tahrirlaş",
                                      constraints: const BoxConstraints(
                                          minWidth: AppSpacing.minTouchTarget,
                                          minHeight: AppSpacing.minTouchTarget),
                                      onPressed: () => onEdit!(i),
                                      icon: Icon(Icons.edit_outlined,
                                          size: 20, color: c.textTertiary),
                                    ),
                                  FormRemoveButton(
                                      onPressed: () => onRemove(i)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

/// Подтверждение удаления/выхода. true — пользователь согласился.
Future<bool> confirmFormAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text("Bekor qiliş"),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style:
              TextButton.styleFrom(foregroundColor: context.colors.destructive),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// «1 234,5» — число без лишнего «,0», разряды и запятая как в
/// [formatHectares].
String formatFormNumber(num? v) => formatAmount(v);

/// Десятичное поле (га, m³, t, m) — та же маска, что в edit
/// ([EditDecimalFormatter]): точка показывается запятой, до [digits] цифр
/// в целой части и [decimals] после запятой.
TextInputFormatter decimalFormatter({int digits = 6, int decimals = 4}) =>
    EditDecimalFormatter(maxIntDigits: digits, maxDecimals: decimals);

/// Текст для озвучки проверки: при нескольких ошибках — их число и первая.
String formErrorSummary(int count, String first) =>
    count > 1 ? "$count ta maydon töldirilmagan. $first" : first;

/// Форма или шторка не прошла проверку: закрыть клавиатуру, прокрутить к
/// полю с ошибкой и озвучить её — подпись под полем TalkBack сам не читает.
void revealSheetError(BuildContext context, GlobalKey? field, String message) {
  FocusScope.of(context).unfocus();
  SemanticsService.sendAnnouncement(
      View.of(context), message, Directionality.of(context));
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final ctx = field?.currentContext;
    if (ctx == null || !ctx.mounted) return;
    Scrollable.ensureVisible(
      ctx,
      duration: AppMotion.of(ctx, AppMotion.page),
      curve: AppMotion.easeOut,
      alignment: 0.2,
    );
  });
}
