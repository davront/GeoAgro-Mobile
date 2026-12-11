import 'package:flutter/material.dart';

import 'package:agro_employee_public/design_system/components/controls.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

import '../../../../../localization/app_strings.dart';
import '../../../../core/utils/area_format.dart';
import '../../../../data/model/plantation/nearby_plantation_model.dart';
import '../../../google_map/map_colors.dart';
import '../../../tasks/view/widgets/section_ui.dart' show tabular;

String nearbyStatusLabel(String status) => switch (status) {
      NearbyStatus.approved => AppStrings.statusApproved,
      NearbyStatus.rejected => AppStrings.statusRejected,
      _ => AppStrings.statusPending,
    };

/// Цвет контура — тот же, что у статусов на остальных картах.
Color nearbyMapColor(String status) => switch (status) {
      NearbyStatus.approved => MapColors.approved,
      NearbyStatus.rejected => MapColors.rejected,
      _ => MapColors.pending,
    };

AppStatus _appStatus(String status) => switch (status) {
      NearbyStatus.approved => AppStatus.approved,
      NearbyStatus.rejected => AppStatus.rejected,
      _ => AppStatus.pending,
    };

String _distanceLabel(double meters) {
  if (meters == 0) return AppStrings.nearbyInside;
  return meters < 1000 ? formatMeters(meters) : formatKm(meters / 1000);
}

/// Строка плантации — в списке (внутри общего блока) и в панели
/// выбранной плантации на карте.
class NearbyPlantationCard extends StatelessWidget {
  final NearbyPlantation plantation;
  final VoidCallback? onTap;

  /// Кнопки справа в строке статуса: «Xaritada» в списке, «Batafsil» на карте.
  final List<Widget> actions;

  const NearbyPlantationCard({
    super.key,
    required this.plantation,
    this.onTap,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = plantation;
    final titleStyle =
        AppTypography.headlineSmall(context).copyWith(color: c.textPrimary);
    final secondary = AppTypography.secondary(context)
        .copyWith(color: c.textSecondary, fontFeatures: tabular);
    final meta = AppTypography.caption(context)
        .copyWith(color: c.textTertiary, fontFeatures: tabular);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.ms,
            AppSpacing.sm, actions.isEmpty ? AppSpacing.ms : 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    p.farmerName ?? "Nomaʼlum fermer",
                    style: titleStyle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.ms),
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: Text(
                    formatHectares(p.chegaraArea),
                    style: titleStyle.copyWith(fontFeatures: tabular),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              [
                if (p.districtName != null && p.districtName!.isNotEmpty)
                  p.districtName!,
                AppStrings.plantationNo('${p.id}'),
                if (p.distance != null) _distanceLabel(p.distance!),
              ].join(" · "),
              style: secondary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (p.fruits.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                p.fruits.join(", "),
                style: meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                // Чипы забирают всё место до кнопок и переносятся, а не
                // обрезаются.
                Expanded(
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      AppStatusChip(
                        label: nearbyStatusLabel(p.status),
                        status: _appStatus(p.status),
                      ),
                      if (p.isMine)
                        const AppStatusChip(
                          label: AppStrings.nearbyMine,
                          status: AppStatus.approved,
                          icon: Icons.person_outline_rounded,
                        ),
                    ],
                  ),
                ),
                ...actions,
              ],
            ),
          ],
        ),
      ),
    );
  }
}
