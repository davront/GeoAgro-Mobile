import 'package:flutter/material.dart';

/// Вложенная группа внутри переключателя. Раньше — пунктирная рамка;
/// теперь иерархию задаёт сама карточка, без лишней коробки.
class BorderWidget extends StatelessWidget {
  final List<Widget> children;

  const BorderWidget({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}
