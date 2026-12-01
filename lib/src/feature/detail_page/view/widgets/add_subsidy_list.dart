import '../../../../data/model/plantation/new_plantation_model.dart';
import 'package:flutter/material.dart';

import '../../../../../localization/app_strings.dart';
import 'form_style.dart';

class AddSubsidyList extends StatelessWidget {
  final List<Subsidy> selectedList;
  final void Function(int) removeAt;

  const AddSubsidyList({
    super.key,
    required this.selectedList,
    required this.removeAt,
  });

  static String _v(String? value) =>
      value != null && value.isNotEmpty ? value : 'Nomaʼlum';

  @override
  Widget build(BuildContext context) {
    return FormItemsCard(
      onRemove: removeAt,
      items: [
        for (final detail in selectedList)
          [
            ("Subsidiya yili", _v(detail.year)),
            ("Şartnoma raqami", _v(detail.contractNumber)),
            (
              "Subsidiya miqdori",
              "${formatFormNumber(detail.amount ?? 0)}\u00A0söm"
            ),
            (
              "Subsidiya yönalişi",
              AppLocalizedMaps.subsidyTypes[detail.direction ?? 0] ?? 'Nomaʼlum'
            ),
            (
              "Subsidiya samaradorligi",
              (detail.efficiency ?? false) ? "Samarali" : "Samarasiz"
            ),
          ],
      ],
    );
  }
}
