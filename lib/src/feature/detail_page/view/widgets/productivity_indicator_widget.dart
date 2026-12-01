import 'package:flutter/material.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

/// Бонитет 1..100 с шагом 1: ползунок + кнопки −/+ для точной установки.
class ProductivityIndicator extends StatelessWidget {
  final double value;
  final ValueChanged<double> onChanged;

  const ProductivityIndicator({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = value.round().clamp(1, 100);
    void set(int n) => onChanged(n.clamp(1, 100).toDouble());
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Bonitet bali: $v",
            style: AppTypography.secondary(context).copyWith(
              fontWeight: FontWeight.w500,
              color: c.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Row(
            children: [
              IconButton(
                tooltip: "Kamaytiriş",
                onPressed: v > 1 ? () => set(v - 1) : null,
                icon: const Icon(Icons.remove_rounded),
                color: c.accent,
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: c.accent,
                    inactiveTrackColor: c.controlBorder,
                    thumbColor: c.accent,
                    overlayColor: c.accent.withValues(alpha: 0.12),
                    trackHeight: 4,
                    // Без тени: на светлом фоне она читалась как чёрная
                    // кромка, на тёмном пропадала — бегунок одинаков в
                    // обеих темах.
                    thumbShape: const RoundSliderThumbShape(
                        elevation: 0, pressedElevation: 0),
                  ),
                  child: Slider(
                    value: v.toDouble(),
                    min: 1,
                    max: 100,
                    divisions: 99,
                    label: "$v",
                    semanticFormatterCallback: (d) =>
                        "Bonitet bali ${d.round()}",
                    onChanged: (d) => set(d.round()),
                  ),
                ),
              ),
              IconButton(
                tooltip: "Oşiriş",
                onPressed: v < 100 ? () => set(v + 1) : null,
                icon: const Icon(Icons.add_rounded),
                color: c.accent,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
