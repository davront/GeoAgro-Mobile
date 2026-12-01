import 'package:flutter/material.dart';

import 'form_style.dart';

class SubsidiyaButton extends StatefulWidget {
  final Widget? widget;

  const SubsidiyaButton({super.key, this.widget});

  @override
  State<SubsidiyaButton> createState() => _SubsidiyaButtonState();
}

class _SubsidiyaButtonState extends State<SubsidiyaButton> {
  // Двойной тап не открывает вторую шторку поверх первой.
  bool _open = false;

  Future<void> _show() async {
    if (_open) return;
    _open = true;
    try {
      await showFormSheet(context, (_) => widget.widget ?? const SizedBox());
    } finally {
      _open = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: FormAddRow(
        label: "Subsidiya qöşiş",
        inset: 0,
        onPressed: _show,
      ),
    );
  }
}
