import 'package:flutter/material.dart';

import 'package:agro_employee_public/design_system/components/controls.dart'
    show AppStatus;
import 'package:agro_employee_public/design_system/tokens/colors.dart';

/// Контуры поверх спутника (карта всегда тёмная): яркие тона тёмной темы,
/// одни и те же на всех картах и в легендах.
class MapColors {
  MapColors._();

  static const Color approved = AppColors.tintDark;
  static const Color pending = AppColors.statusPendingDark;
  static const Color rejected = AppColors.statusRejectedDark;

  /// Цвет контура по статусу из [plantationStatus].
  static Color of(AppStatus status) => switch (status) {
        AppStatus.approved => approved,
        AppStatus.rejected => rejected,
        _ => pending,
      };

  /// Контур, который рисует пользователь.
  static const Color drawing = AppColors.infoDark;

  /// Тёмный подслой под линией рисования — контраст на светлых участках.
  static const Color underlay = Color(0x99000000);

  /// Участки внутри плантации (GA-32) и граница плантации при их рисовании.
  static const Color subFruit = Color(0xFF30D158);
  static const Color subEmpty = Color(0xFFFFD60A);
  static const Color subNotUsable = Color(0xFFFF453A);
  static const Color contour = Colors.white;
}

/// Точка цвета контура. Тёмная обводка держит 3:1 на светлом стекле,
/// яркая заливка — на тёмном.
class MapDot extends StatelessWidget {
  final Color color;
  const MapDot({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0x8A000000)),
      ),
    );
  }
}

/// Пункт легенды: точка + подпись.
class MapLegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const MapLegendItem({super.key, required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MapDot(color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium,
        ),
      ],
    );
  }
}
