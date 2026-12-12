import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Какой участок рисуют внутри плантации (GA-32). Все три не пересекаются
/// друг с другом; экономически неэффективная зона, шпалеры и орошение
/// остаются числом.
enum SubAreaKind { fruit, empty, notUsable }

/// Запрос на рисование участка: экран `/subAreaDraw` возвращает точки
/// (`List<LatLng>`) или null, если вышли без «Tayyor».
class SubAreaRequest {
  final SubAreaKind kind;

  /// Заголовок экрана — подпись поля формы («Oçiq maydon» и т. п.).
  final String title;
  final List<LatLng> contour;

  /// Уже нарисованные участки, кроме этого: видны на карте своими
  /// цветами, пересекать их нельзя.
  final List<(SubAreaKind, List<LatLng>)> others;

  /// Сумма площадей остальных участков (нарисованных и введённых числом).
  final double otherAreasHa;
  final double contourHa;

  /// Прежний полигон при «Qayta çiziş».
  final List<LatLng>? initial;

  const SubAreaRequest({
    required this.kind,
    required this.title,
    required this.contour,
    required this.others,
    required this.otherAreasHa,
    required this.contourHa,
    this.initial,
  });

  List<List<LatLng>> get exclusiveOthers => [for (final (_, p) in others) p];
}
