import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/spacing.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

import '../../../../core/routes/app_route_names.dart';
import '../../../../core/utils/area_format.dart';
import '../../../../core/utils/plantation_location_guard.dart';
import '../../../google_map/sub_area_request.dart';
import '../../vm/sub_area_form.dart';

/// Число → рисунок (GA-32): проверка суммы и «рядом с плантацией», экран
/// рисования участка, полигон в форму. Ошибки — у поля: тост из шторки
/// мевы не виден под ней. [gate] — подмена проверки GPS в тестах.
Future<void> drawSubArea(
  BuildContext context,
  SubAreaForm form,
  SubAreaKind kind, {
  Future<String?> Function(List<(double, double)> contour)? gate,
}) async {
  if (form.subAreaBusy) return;
  final request = form.subAreaRequest(kind);
  if (request == null) return;
  form.setSubAreaBusy(true);
  try {
    final near = await (gate ??
        PlantationLocationGuard.checkCanDrawSubArea)(form.subAreaContourPairs);
    if (!context.mounted) return;
    if (near != null) {
      form.subAreaFail(form.subAreaField(kind), near);
      return;
    }
    final points = await context.push<List<LatLng>>(
      "${AppRouteNames.home}${AppRouteNames.subAreaDraw}",
      extra: request,
    );
    if (points != null) form.applySubArea(kind, points);
  } finally {
    form.setSubAreaBusy(false);
  }
}

/// Под полем площади: «Xaritada çiziş» или итог рисунка с «Qayta çiziş»
/// и «Öçiriş».
class SubAreaDrawRow extends StatelessWidget {
  final SubAreaForm form;
  final SubAreaKind kind;

  const SubAreaDrawRow({super.key, required this.form, required this.kind});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (form.subAreaLocked(kind)) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Text(
          "Bir neçta maydon çizilgan — özgartiriş faqat veb-saytda",
          style:
              AppTypography.caption(context).copyWith(color: c.textSecondary),
        ),
      );
    }
    final drawn = form.drawnHa(kind);
    if (drawn == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed:
              form.subAreaBusy ? null : () => drawSubArea(context, form, kind),
          icon: form.subAreaBusy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.draw_rounded, size: 20),
          label: const Text("Xaritada çiziş"),
        ),
      );
    }
    final entered = form.enteredHa(kind);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              if (entered != null) "Kiritilgan: ${formatHectares(entered)}",
              "Çizilgan: ${formatHectares(drawn)}",
            ].join(" → "),
            style:
                AppTypography.caption(context).copyWith(color: c.textSecondary),
          ),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              TextButton.icon(
                onPressed: form.subAreaBusy
                    ? null
                    : () => drawSubArea(context, form, kind),
                icon: const Icon(Icons.edit_location_alt_rounded, size: 20),
                label: const Text("Qayta çiziş"),
              ),
              TextButton.icon(
                onPressed: () => form.clearSubArea(kind),
                style: TextButton.styleFrom(foregroundColor: c.destructive),
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                label: const Text("Öçiriş"),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
