import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:agro_employee_public/design_system/components/banners.dart';
import 'package:agro_employee_public/design_system/tokens/adaptive_colors.dart';
import 'package:agro_employee_public/design_system/tokens/typography.dart';

import '../../../../core/routes/app_route_names.dart';
import '../../../../core/utils/area_format.dart';
import '../../../detail_page/view/widgets/form_style.dart';
import '../../../google_map/contour_edit_request.dart';
import '../../vm/edit_vm.dart';

/// Контур плантации в «Tahrirlaş (joyida)»: площадь и необязательная
/// перерисовка. Новый контур уходит при «Saqlaş».
class EditContourSection extends StatelessWidget {
  final EditVM edit;
  final GlobalKey? sectionKey;

  const EditContourSection({super.key, required this.edit, this.sectionKey});

  Future<void> _redraw(BuildContext context) async {
    final id = edit.plantationModel.id;
    if (id == null) return;
    final points = await context.push<List<LatLng>>(
      "${AppRouteNames.home}${AppRouteNames.contourEdit}",
      extra: ContourEditRequest(
        plantationId: id,
        contour: [
          for (final c in edit.plantationModel.coordinates ?? const [])
            if (c.latitude != null && c.longitude != null)
              LatLng(c.latitude!, c.longitude!),
        ],
      ),
    );
    if (points == null || !context.mounted) return;
    edit.applyContour(points);
    // Участки должны остаться внутри — иначе бэк отклонит сохранение.
    final subAreas = edit.validateAllSubAreas();
    if (subAreas != null) {
      AppSnackBar.show(context,
          message: "Yangi çegara: ${subAreas.$2}",
          type: AppBannerType.warning,
          duration: const Duration(seconds: 6));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasContour =
        (edit.plantationModel.coordinates ?? const []).isNotEmpty;
    final area = edit.plantationModel.chegaraArea;
    final changed = edit.contourChanged;
    return FormSection(
      key: sectionKey,
      title: "Plantatsiya çegarasi",
      children: [
        Row(
          children: [
            Expanded(
              child: Text("Çegara maydoni",
                  style: AppTypography.body(context)
                      .copyWith(color: c.textPrimary)),
            ),
            Text(
              area == null ? "—" : formatHectares(area),
              style: AppTypography.title(context).copyWith(
                color: c.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        if (changed)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text("Yangi çegara — saqlaş tugmasi bosilganda yuboriladi",
                style: AppTypography.caption(context)
                    .copyWith(color: c.textSecondary)),
          ),
        FormErrorText(edit.errorFor('coordinates')),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: () => _redraw(context),
              icon: const Icon(Icons.edit_location_alt_rounded, size: 20),
              label:
                  Text(hasContour ? "Çegarani qayta çiziş" : "Çegarani çiziş"),
            ),
            if (changed)
              TextButton(
                onPressed: edit.resetContour,
                child: const Text("Bekor qiliş"),
              ),
          ],
        ),
      ],
    );
  }
}
