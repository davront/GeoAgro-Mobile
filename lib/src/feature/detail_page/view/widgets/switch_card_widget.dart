import 'package:flutter/material.dart';
import 'package:agro_employee_public/design_system/components/controls.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/motion.dart';
import 'package:agro_employee_public/design_system/tokens/radii.dart';

import 'form_style.dart';

/// Строка-переключатель в своей inset-grouped карточке. Вложенные поля
/// раскрываются внутри той же карточки (AnimatedSize + fade). Вложенный
/// в другую карточку переключатель сливается с ней — коробка в коробке
/// не появляется.
class CustomSwitchCard extends StatelessWidget {
  final String label;
  final String? subtitle;
  final bool switchValue;
  final Function(bool) onChanged;
  final List<Widget> childWidgets;

  /// Боковой отступ строки и вложенных полей. 0 — когда карточка лежит
  /// на фоне того же цвета (шторка) и края должны совпасть с полями.
  final double inset;

  const CustomSwitchCard({
    super.key,
    required this.label,
    this.subtitle,
    required this.switchValue,
    required this.onChanged,
    this.childWidgets = const [],
    this.inset = 16,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final open = switchValue && childWidgets.isNotEmpty;
    // Material вместо Container: InkWell строки рисует отклик на карточке.
    return Material(
      color: c.surfaceVariant,
      // Без отступа скругление срезало бы текст строки по углам.
      borderRadius: BorderRadius.circular(inset == 0 ? 0 : AppRadii.card),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSwitchTile(
            title: label,
            subtitle: subtitle,
            value: switchValue,
            onChanged: (v) => onChanged(v),
            padding: EdgeInsets.symmetric(horizontal: inset),
          ),
          AnimatedSize(
            duration: formMotion(context),
            curve: AppMotion.easeOut,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: formMotion(context, 220),
              child: open
                  ? Padding(
                      key: const ValueKey(true),
                      padding: EdgeInsets.fromLTRB(inset, 0, inset, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: childWidgets,
                      ),
                    )
                  : const SizedBox(
                      key: ValueKey(false), width: double.infinity),
            ),
          ),
        ],
      ),
    );
  }
}

/// Несколько [CustomSwitchCard] одной inset-grouped карточкой: строки
/// разделены волосяной линией от текста, как у GroupedTile.
class FormSwitchGroup extends StatelessWidget {
  final List<Widget> children;

  const FormSwitchGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surfaceVariant,
      borderRadius: BorderRadius.circular(AppRadii.card),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(left: 16),
                child:
                    Divider(height: 0.5, thickness: 0.5, color: c.cardDivider),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}
