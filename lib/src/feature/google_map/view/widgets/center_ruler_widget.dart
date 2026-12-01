import 'package:flutter/material.dart';

/// Прицел в центре карты: «+» ставит вершину ровно сюда.
/// Белый поверх спутниковой карты в обеих темах — карта всегда спутник,
/// поэтому цвет темы здесь не нужен.
class CenterRulerWidget extends StatelessWidget {
  const CenterRulerWidget({super.key});

  @override
  Widget build(BuildContext context) {
    const shadow = [BoxShadow(color: Color(0x59000000), blurRadius: 3)];
    return IgnorePointer(
      child: Center(
        child: SizedBox.square(
          dimension: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Тонкий тёмный контур вместо тени: тень круга без заливки
              // легла бы тёмным диском внутрь кольца.
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0x4D000000)),
                ),
                padding: const EdgeInsets.all(1),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
              Container(
                width: 2,
                height: 14,
                decoration:
                    const BoxDecoration(color: Colors.white, boxShadow: shadow),
              ),
              Container(
                width: 14,
                height: 2,
                decoration:
                    const BoxDecoration(color: Colors.white, boxShadow: shadow),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
