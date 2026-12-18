import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:agro_employee_public/src/core/utils/validation_utils.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:agro_employee_public/design_system/components/buttons.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

import '../../../../../localization/app_strings.dart';
import '../../../../core/widgets/main_button.dart';
import '../../../../data/model/task/task_status.dart';
import 'section_ui.dart';

/// Спрашивает комментарий к действию исполнителя.
/// Возвращает текст, либо `null` если пользователь закрыл лист.
/// [initialText] — черновик, не ушедший в прошлый раз.
Future<String?> showTaskCommentSheet(
  BuildContext context, {
  required TaskAction action,
  String? initialText,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    // С клавиатурой на 360×640 лист растёт на весь экран: верх — под статус-бар.
    useSafeArea: true,
    // Свайп закрывает лист мимо PopScope и терял бы текст; закрытие —
    // кнопкой, «назад» или тапом мимо, они спрашивают подтверждение.
    enableDrag: false,
    backgroundColor: context.colors.surfaceVariant,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
    ),
    builder: (context) =>
        _TaskCommentSheet(action: action, initialText: initialText),
  );
}

class _TaskCommentSheet extends StatefulWidget {
  final TaskAction action;
  final String? initialText;

  const _TaskCommentSheet({required this.action, this.initialText});

  @override
  State<_TaskCommentSheet> createState() => _TaskCommentSheetState();
}

class _TaskCommentSheetState extends State<_TaskCommentSheet> {
  late final _controller = TextEditingController(text: widget.initialText);
  String? _errorText;
  int _errors = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (widget.action.commentRequired && text.isEmpty) {
      HapticFeedback.heavyImpact();
      setState(() {
        _errorText = AppStrings.taskCommentEmptyError;
        _errors++;
      });
      return;
    }
    Navigator.of(context).pop(text);
  }

  // Написанный комментарий не теряем молча: назад и тап мимо листа спрашивают.
  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.taskCommentDiscardTitle),
        content: const Text(AppStrings.taskCommentDiscardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(AppStrings.taskCommentDiscardStay),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style:
                TextButton.styleFrom(foregroundColor: ctx.colors.destructive),
            child: const Text(AppStrings.taskCommentDiscardLeave),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final label = widget.action.commentRequired
        ? AppStrings.taskCommentRequired
        : AppStrings.taskComment;
    // Empty send: ≈6 dp shake, 3 cycles.
    final field = TweenAnimationBuilder<double>(
      tween: Tween(end: _errors.toDouble()),
      duration: AppMotion.page,
      builder: (_, v, child) => Transform.translate(
        offset: Offset(reduce ? 0 : math.sin((v % 1) * math.pi * 6) * 6, 0),
        child: child,
      ),
      child: AnimatedSize(
        duration: AppMotion.of(context, AppMotion.fast),
        curve: AppMotion.easeOut,
        alignment: Alignment.topCenter,
        child: TextField(
          controller: _controller,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          // ponytail: 1000 — предел наугад, бэкенд границу не отдаёт;
          // сверить с моделью Task.comment.
          maxLength: 1000,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          inputFormatters: [
            FilteringTextInputFormatter.allow(
                ValidationUtils.commentCharsetFormatter),
          ],
          textCapitalization: TextCapitalization.sentences,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          style: AppTypography.input(context).copyWith(color: c.textPrimary),
          onChanged: (_) {
            if (_errorText != null) setState(() => _errorText = null);
          },
          // Заливка, фокус и ошибка — из inputDecorationTheme.
          decoration: InputDecoration(
            hintText: AppStrings.taskCommentHint,
            hintStyle: TextStyle(color: c.textTertiary),
            errorText: _errorText,
          ),
        ),
      ),
    );
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (context, value, child) => PopScope(
        canPop: value.text.trim().isEmpty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmLeave();
        },
        child: child!,
      ),
      // Над клавиатурой на 360×640 и ts 1.3 поле в 6 строк не влезает:
      // лист прокручивается, а не обрезает кнопку.
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: AppSpacing.screenPadding,
          right: AppSpacing.screenPadding,
          // Ручки нет (свайп выключен) — сверху тот же воздух, что у шторок
          // форм с ручкой.
          top: 24.r,
          bottom: MediaQuery.viewInsetsOf(context).bottom +
              MediaQuery.paddingOf(context).bottom +
              16.r,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 4.r),
              child: Text(
                widget.action.label,
                textAlign: TextAlign.center,
                style:
                    AppTypography.title(context).copyWith(color: c.textPrimary),
              ),
            ),
            SizedBox(height: 20.r),
            // Подпись — часть поля для TalkBack: после ввода он всё равно
            // назовёт поле (hint тогда уже не читается).
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ExcludeSemantics(child: GroupedHeader(label)),
                  Semantics(label: label, child: field),
                ],
              ),
            ),
            SizedBox(height: 20.r),
            MainButton(text: AppStrings.taskCommentSend, onTap: _submit),
            SizedBox(height: 4.r),
            Center(
              child: AppButtonText(
                text: AppStrings.buttonCancel,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
