import '../../../../../localization/app_strings.dart';
import 'package:agro_employee_public/src/data/model/plantation/edit_plantation.dart';
import 'package:flutter/material.dart';

import '../../../detail_page/view/widgets/form_style.dart';
import 'edit_dialogs.dart';

class EditSubsidyList extends StatelessWidget {
  final List<Subsidy> selectedList;
  final void Function(int) removeAt;

  const EditSubsidyList({
    super.key,
    required this.selectedList,
    required this.removeAt,
  });

  static String _v(String? value) =>
      value != null && value.isNotEmpty ? value : 'Nomaʼlum';

  @override
  Widget build(BuildContext context) {
    return FormItemsCard(
      onRemove: (index) async {
        final ok = await confirmEditAction(
          context,
          title: "Subsidiyani öçirasizmi?",
          message: "Subsidiya röyxatdan olib taşlanadi.",
        );
        if (ok) removeAt(index);
      },
      items: [
        for (final detail in selectedList)
          [
            ("Subsidiya yili", _v(detail.year?.toString())),
            ("Şartnoma raqami", _v(detail.contractNumber)),
            (
              "Subsidiya miqdori",
              detail.amount == null
                  ? 'Nomaʼlum'
                  : "${formatFormNumber(detail.amount)}\u00A0söm"
            ),
            (
              "Subsidiya yönalişi",
              AppLocalizedMaps.subsidyTypes[detail.direction] ?? 'Nomaʼlum'
            ),
            (
              "Subsidiya samaradorligi",
              detail.efficiency == null
                  ? 'Nomaʼlum'
                  : detail.efficiency!
                      ? "Ha"
                      : "Yöq"
            ),
          ],
      ],
    );
  }
}
