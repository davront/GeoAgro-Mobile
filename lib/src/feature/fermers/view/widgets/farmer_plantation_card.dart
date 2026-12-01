import 'package:flutter/material.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../../../core/utils/date_utils.dart' as app_date;

import '../../../../data/model/farmer/farmer_plantation_model.dart';
import '../../vm/farmers_statistics_vm.dart'
    show PlantationStatus, PlantationStatusX;
import 'package:agro_employee_public/design_system/components/controls.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';
import 'farmer_ui.dart';

class FarmerPlantationCard extends StatelessWidget {
  final FarmerPlantation plantation;
  final VoidCallback? onTap;

  const FarmerPlantationCard({
    super.key,
    required this.plantation,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = plantation;
    final rejected = !p.isChecked && p.isRejected == true;
    final (status, statusLabel) = p.isChecked
        ? (AppStatus.approved, PlantationStatus.approved.labelUz)
        : rejected
            ? (AppStatus.rejected, PlantationStatus.rejected.labelUz)
            : (AppStatus.pending, PlantationStatus.pending.labelUz);
    final moderatedLabel = p.isChecked
        ? "Tasdiqlangan"
        : rejected
            ? "Rad etilgan"
            : "Körib çiqilgan";

    final secondary =
        AppTypography.secondary(context).copyWith(color: c.textSecondary);
    final footnote =
        AppTypography.caption(context).copyWith(color: c.textTertiary);
    const tabular = [FontFeature.tabularFigures()];
    final heading = AppTypography.headlineSmall(context)
        .copyWith(color: c.textPrimary, fontFeatures: tabular);

    final fertility = p.fertilityScore;
    final facts = <String>[
      if (p.coordinates.isNotEmpty) "${p.coordinates.length} ta koordinata",
      // Есть балл «Unumdorlik N%» — флаг «Unumdor» его только повторит.
      if (p.isFertile == true && fertility == null) "Unumdor",
    ];

    return FarmerPressable(
      // «ID: 5» уже в тексте — добавляем только что это плантация.
      semanticLabel: "Plantatsiya",
      tapHint: "plantatsiyani oçiş",
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        decoration: farmerCardDecoration(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    AppStrings.plantationNo(p.id),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: heading,
                  ),
                ),
                Text(
                  farmerHectares(p.totalArea),
                  style: heading,
                ),
              ],
            ),
            if (p.districtName != null || p.gardenEstablishedYear != null) ...[
              SizedBox(height: 4.r),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p.districtName ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: secondary,
                    ),
                  ),
                  if (p.gardenEstablishedYear != null)
                    Text("Yil: ${p.gardenEstablishedYear}",
                        style: secondary.copyWith(fontFeatures: tabular)),
                ],
              ),
            ],
            if (fertility != null || facts.isNotEmpty) ...[
              SizedBox(height: 8.r),
              Text.rich(
                TextSpan(children: [
                  if (fertility != null) ...[
                    TextSpan(
                        text: "Unumdorlik ",
                        style: TextStyle(color: c.textTertiary)),
                    TextSpan(
                      text: "${farmerOneDecimal(fertility)}%",
                      style: TextStyle(
                          color: c.textPrimary, fontFeatures: tabular),
                    ),
                    if (facts.isNotEmpty) const TextSpan(text: "  ·  "),
                  ],
                  TextSpan(text: facts.join("  ·  ")),
                ]),
                style: AppTypography.caption(context)
                    .copyWith(color: c.textSecondary),
              ),
            ],
            if (p.createdBy != null) ...[
              SizedBox(height: 4.r),
              Text(
                "Yaratgan: ${farmerCreatorLabel(p.createdBy!.fullName, p.createdBy!.username)}",
                style: footnote,
              ),
            ],
            if (p.createdAt != null) ...[
              SizedBox(height: 2.r),
              Text(
                "Yaratilgan: ${_formatDate(p.createdAt!)}",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: footnote.copyWith(fontFeatures: tabular),
              ),
            ],
            if (p.moderatedAt != null) ...[
              SizedBox(height: 2.r),
              Text(
                "$moderatedLabel: ${_formatDate(p.moderatedAt!)}",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: footnote.copyWith(fontFeatures: tabular),
              ),
            ],
            SizedBox(height: 10.r),
            AppStatusChip(label: statusLabel, status: status),
          ],
        ),
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      return app_date.DateUtils.formatDateTime(
          DateTime.parse(dateString).toLocal());
    } catch (e) {
      return dateString;
    }
  }
}
