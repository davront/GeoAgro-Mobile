import 'package:agro_employee_public/src/data/model/plantation/edit_plantation.dart';
import 'package:agro_employee_public/src/core/utils/date_utils.dart'
    show plantedDateLabel;
import 'package:agro_employee_public/src/core/utils/area_format.dart';
import 'package:flutter/material.dart';
import 'package:agro_employee_public/localization/app_strings.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../detail_page/view/widgets/form_style.dart';
import 'edit_dialogs.dart';

/// Как formatHectares: «2,5 t», «1 200 t».
final _tonnes = NumberFormat('#,##0.##', 'uz');

class EditFruitArea extends ConsumerWidget {
  final List<FruitArea> selectedDetails;
  final void Function(int) removeDetailAt;
  final void Function(int, WidgetRef, BuildContext) editDetailAt;

  const EditFruitArea({
    super.key,
    required this.selectedDetails,
    required this.removeDetailAt,
    required this.editDetailAt,
  });

  static String _v(String? value) =>
      value != null && value.isNotEmpty ? value : 'Nomaʼlum';

  /// 3.0 → "3 ga", 2.5 → "2,5 ga", null → «Noma’lum».
  static String _ga(num? v) => v == null ? 'Nomaʼlum' : formatHectares(v);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FormItemsCard(
      onRemove: (index) async {
        final ok = await confirmEditAction(
          context,
          title: "Meva maydonini öçirasizmi?",
          message: "Maydon röyxatdan olib taşlanadi.",
        );
        if (ok) removeDetailAt(index);
      },
      onEdit: (index) => editDetailAt(index, ref, context),
      items: [
        for (final detail in selectedDetails)
          [
            (
              "Meva turi",
              _v(detail.fruitName ?? detail.fruit?.toString() ?? "")
            ),
            (
              "Meva navi",
              _v(detail.varietyName ?? detail.variety?.toString() ?? "")
            ),
            if (detail.iqtisodiysamarasiz == true)
              (
                "Iqtisodiy samarasiz maydon",
                _ga(detail.economicInefficientArea)
              )
            else ...[
              (
                AppStrings.fieldRootstockType,
                _v(detail.rootstockName ?? detail.rootstock?.toString() ?? "")
              ),
              (
                "Ekilgan sana",
                _v(plantedDateLabel(detail.plantedDate, detail.plantedYear))
              ),
              ("Maydon", _ga(detail.area)),
              ("Köçat sxemasi", _v(detail.schema)),
              (
                "Himoya tösiq bilan öralganmi",
                detail.fenced == true ? 'Ha' : "Yöq"
              ),
              (
                "Kutilayotgan hosil",
                detail.weight == null
                    ? '—'
                    : "${_tonnes.format(detail.weight)} t"
              ),
            ],
          ],
      ],
    );
  }
}
