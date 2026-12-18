import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Перерисовка контура плантации в «Tahrirlaş (joyida)»: экран
/// `/contourEdit` возвращает новые точки (`List<LatLng>`) или null.
class ContourEditRequest {
  final int plantationId;
  final List<LatLng> contour;

  const ContourEditRequest({required this.plantationId, required this.contour});
}
