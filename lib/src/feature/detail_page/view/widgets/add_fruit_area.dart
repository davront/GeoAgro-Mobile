import '../../../../data/model/plantation/new_plantation_model.dart';
import '../../../../core/utils/date_utils.dart' show plantedDateLabel;
import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:agro_employee_public/localization/app_strings.dart';

import 'form_style.dart';

class AddFruitArea extends StatelessWidget {
  final List<FruitArea> selectedDetails;

  final void Function(int) removeDetailAt;
  final void Function(int)? onEdit;

  const AddFruitArea({
    super.key,
    required this.selectedDetails,
    required this.removeDetailAt,
    this.onEdit,
  });

  static String _v(String? value) =>
      value != null && value.isNotEmpty ? value : "Nomaʼlum";

  @override
  Widget build(BuildContext context) {
    return FormItemsCard(
      onRemove: removeDetailAt,
      onEdit: onEdit,
      items: [
        for (int index = 0; index < selectedDetails.length; index++)
          _rows(selectedDetails[index]),
      ],
    );
  }

  List<(String, String)> _rows(FruitArea detail) => [
        ("Meva turi", _v(detail.fruitName ?? detail.fruit?.toString() ?? "")),
        (
          "Meva navi",
          _v(detail.varietyName ?? detail.variety?.toString() ?? "")
        ),
        if (detail.iqtisodiysamarasiz == true)
          (
            "Iqtisodiy samarasiz maydon",
            formatHectares(detail.economicInefficientArea ?? 0)
          )
        else ...[
          (
            AppStrings.fieldRootstockType,
            _v(detail.rootstockName ?? detail.rootstock?.toString() ?? "")
          ),
          (
            "Ekilgan sana",
            _v(plantedDateLabel(
                detail.plantedDate, int.tryParse(detail.plantedYear ?? "")))
          ),
          ("Maydon", formatHectares(detail.area ?? 0)),
          // На API «4X2», на экране «4 × 2».
          ("Köçat sxemasi", _v(detail.schema?.replaceAll('X', ' × '))),
          ("Himoya tösiği bilan öralgan", detail.fenced == true ? 'Ha' : "Yöq"),
          (
            "Kutilayotgan hosil",
            detail.weight == null ? '—' : "${formatFormNumber(detail.weight)} t"
          ),
        ],
      ];
}
